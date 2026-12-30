import SwiftUI
import QuartzCore

/// Miernik z menu czasu szczytu. Menu jest poza widokiem, który obserwuje odczyty radia: przy podłączonym radiu
/// odczyty przychodzą kilka razy na sekundę, a menu w odświeżanym widoku migało i nie dało się nic wybrać.
struct SMeterGauge: View {
    let meters: RigMeters
    let transmitting: Bool
    let connected: Bool
    let hasPowerMeter: Bool
    let ratedPower: Int
    let powerSetting: Int?
    @Binding var peakHold: Double

    var body: some View {
        SMeterFace(meters: meters, transmitting: transmitting, connected: connected, hasPowerMeter: hasPowerMeter,
                   ratedPower: ratedPower, powerSetting: powerSetting, peakHold: peakHold)
            .overlay(alignment: .topTrailing) {
                Menu {
                    peakItems
                } label: {
                    Image(systemName: "pin.circle")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .padding(6)
                .help(L("Szczyt S-metra: czas przytrzymania"))
            }
            .contextMenu { peakItems }
    }

    @ViewBuilder
    private var peakItems: some View {
        Picker(L("Szczyt S-metra"), selection: $peakHold) {
            Text(L("wyłączony")).tag(0.0)
            Text("1 s").tag(1.0)
            Text("1,5 s").tag(1.5)
            Text("2 s").tag(2.0)
            Text("3 s").tag(3.0)
            Text("5 s").tag(5.0)
            Text(L("do naciśnięcia PTT (RGR)")).tag(-1.0)
        }
    }
}

/// Wskazówkowy miernik obok częstotliwości: przy odbiorze S-metr (S1–S9, +20…+60 dB), przy nadawaniu moc
/// wyjściowa w W (skala do mocy maksymalnej radia) - jeśli radio podaje miernik mocy; w przeciwnym razie
/// napis TX i moc ustawiona. Wskazówka porusza się sprężyście, jak w mierniku analogowym.
struct SMeterFace: View {
    @ObservedObject var meters: RigMeters
    let transmitting: Bool
    let connected: Bool
    let hasPowerMeter: Bool
    let ratedPower: Int
    let powerSetting: Int?
    /// Przytrzymanie szczytu (s; 0 - wyłączone, -1 - do PTT).
    let peakHold: Double

    /// Położenie drugiej wskazówki (szczyt S-metra); nil - nie pokazujemy.
    private var peakPosition: Double? {
        guard connected, !transmitting, peakHold != 0, let peak = meters.peakDB else { return nil }
        return Self.sPosition(peak)
    }

    /// Położenie wskazówki 0…1 na łuku.
    private var position: Double {
        guard connected else { return 0 }
        if transmitting {
            guard hasPowerMeter, ratedPower > 0 else { return 0 }
            return min(max(meters.watts / Double(ratedPower), 0), 1.1).squareRoot() / 1.1.squareRoot()
        }
        guard let db = meters.signalDB else { return 0 }
        return Self.sPosition(db)
    }

    /// Skala S: S0–S9 zajmuje 60 % łuku, S9…S9+60 resztę (jak w radiach).
    static func sPosition(_ db: Double) -> Double {
        let d = min(max(db, -54), 60)
        return d <= 0 ? 0.6 * (d + 54) / 54 : 0.6 + 0.4 * d / 60
    }

    private var readout: String {
        guard connected else { return "—" }
        if transmitting {
            if hasPowerMeter { return String(format: "%.0f W", meters.watts) }
            return powerSetting.map { "TX \($0) W" } ?? "TX"
        }
        guard let db = meters.signalDB else { return "S –" }
        return Self.sLabel(db)
    }

    static func sLabel(_ db: Double) -> String {
        if db >= 1 { return "S9+\(Int((db / 10).rounded()) * 10)" }
        return "S\(max(0, min(9, 9 + Int((db / 6).rounded()))))"
    }

    private var accent: Color { transmitting ? Theme.tx : Theme.accent }

    var body: some View {
        ZStack {
            Canvas { context, size in
                let geo = MeterGeometry(size: size)
                drawScale(context, geo)
            }
            MeterNeedles(position: position, peak: peakPosition,
                         color: transmitting ? Theme.tx : Theme.ink.opacity(0.92), peakColor: Theme.header.opacity(0.85),
                         glow: accent)
                .allowsHitTesting(false)
            VStack {
                Spacer()
                HStack(alignment: .lastTextBaseline) {
                    Text(transmitting ? (hasPowerMeter ? "PO" : "TX") : "S")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(accent.opacity(0.9))
                    if transmitting, meters.swr >= 1 {
                        Text(String(format: "SWR %.1f", meters.swr))
                            .font(.system(size: 12, weight: .semibold, design: .monospaced))
                            .foregroundStyle(meters.swr >= 3 ? Theme.tx : (meters.swr >= 2 ? Theme.warn : Theme.ok))
                    } else if let peak = meters.peakDB, peakPosition != nil {
                        Text(L("max {1}", Self.sLabel(peak)))
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(Theme.header.opacity(0.9))
                    }
                    Spacer()
                    Text(readout)
                        .font(.system(size: 17, weight: .semibold, design: .monospaced))
                        .foregroundStyle(transmitting ? Theme.tx : Theme.text)
                }
            }
            .padding(.horizontal, 10)
            .padding(.bottom, 5)
        }
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))     // wskazówka nie wychodzi poza tarczę
        .background(Theme.well.opacity(0.28), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
            .stroke(transmitting ? Theme.tx.opacity(0.7) : Theme.ink.opacity(0.08)))
        .opacity(connected ? 1 : 0.45)
        .animation(.easeInOut(duration: 0.25), value: transmitting)
        .help(transmitting
              ? (hasPowerMeter ? L("Moc wyjściowa podczas nadawania") : L("To radio nie podaje mocy wyjściowej przez CAT - pokazana moc ustawiona"))
              : L("S-metr (odczyt z radia przez CAT). Przerywana wskazówka - szczyt sygnału; czas przytrzymania: prawy przycisk."))
    }

    private func drawScale(_ context: GraphicsContext, _ geo: MeterGeometry) {
        // łuk skali; przy odbiorze część powyżej S9 na czerwono
        var arc = Path()
        arc.addArc(center: geo.center, radius: geo.radius, startAngle: geo.angle(0), endAngle: geo.angle(1), clockwise: false)
        context.stroke(arc, with: .color(Theme.ink.opacity(0.35)), lineWidth: 1.5)
        if !transmitting {
            var red = Path()
            red.addArc(center: geo.center, radius: geo.radius, startAngle: geo.angle(0.6), endAngle: geo.angle(1), clockwise: false)
            context.stroke(red, with: .color(Theme.tx.opacity(0.85)), lineWidth: 3)
        }
        for tick in ticks {
            let outer = geo.point(tick.position, radius: geo.radius)
            let inner = geo.point(tick.position, radius: geo.radius - (tick.label.isEmpty ? 4 : 9))
            var line = Path()
            line.move(to: inner)
            line.addLine(to: outer)
            let red = !transmitting && tick.position > 0.6
            context.stroke(line, with: .color(red ? Theme.tx : Theme.ink.opacity(0.7)), lineWidth: 1)
            if !tick.label.isEmpty {
                let text = Text(tick.label).font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundColor(red ? Theme.tx : Theme.ink.opacity(0.8))
                context.draw(text, at: geo.point(tick.position, radius: geo.radius + 10))
            }
        }
    }

    private struct Tick {
        let position: Double
        let label: String
    }

    private var ticks: [Tick] {
        if transmitting {
            let rated = Double(max(ratedPower, 1))
            let marks: [Double] = rated <= 20 ? [0, 1, 2.5, 5, 10, rated] : [0, 5, 10, 25, 50, 100, rated]
            return Array(Set(marks.filter { $0 <= rated })).sorted().map { watts in
                Tick(position: (watts / rated).squareRoot() / 1.1.squareRoot(),
                     label: watts == watts.rounded() ? "\(Int(watts))" : String(format: "%.1f", watts))
            }
        }
        var list: [Tick] = []
        for s in 1...9 {
            list.append(Tick(position: Self.sPosition(Double(s - 9) * 6), label: s % 2 == 1 ? "\(s)" : ""))
        }
        for over in [10, 20, 30, 40, 50, 60] {
            list.append(Tick(position: Self.sPosition(Double(over)), label: over % 20 == 0 ? "+\(over)" : ""))
        }
        return list
    }
}

/// Geometria łuku miernika: środek pod dolną krawędzią, łuk ±42° od pionu.
struct MeterGeometry {
    let center: CGPoint
    let radius: CGFloat
    static let span = 84.0

    /// Łuk wypełnia szerokość; promień ograniczony wysokością (miejsce na opisy u góry i odczyt u dołu).
    init(size: CGSize) {
        let byWidth = size.width * 0.6
        let byHeight = (size.height - 44) / (1 - cos(Self.span / 2 * .pi / 180))
        radius = max(min(byWidth, byHeight), 20)
        center = CGPoint(x: size.width / 2, y: radius + 20)
    }

    func angle(_ position: Double) -> Angle {
        .degrees(-90 - Self.span / 2 + Self.span * min(max(position, 0), 1))
    }

    func point(_ position: Double, radius r: CGFloat) -> CGPoint {
        let a = angle(position).radians
        return CGPoint(x: center.x + r * CGFloat(cos(a)), y: center.y + r * CGFloat(sin(a)))
    }
}

/// Wskazówki miernika. Ruch liczy Core Animation, poza programem: jako animacja SwiftUI wskazówka przeliczała układ
/// całego okna głównego w każdej klatce, przez cały czas, gdy radio podawało zmienny S-metr (raport Pawła SP5DNA z 30.12).
struct MeterNeedles: NSViewRepresentable {
    let position: Double
    let peak: Double?
    let color: Color
    let peakColor: Color
    let glow: Color

    func makeNSView(context: Context) -> MeterNeedlesView { MeterNeedlesView() }

    func updateNSView(_ view: MeterNeedlesView, context: Context) {
        view.setColors(needle: NSColor(color), peak: NSColor(peakColor), glow: NSColor(glow))
        view.show(position: position, peak: peak)
    }
}

final class MeterNeedlesView: NSView {
    private let needle = CAShapeLayer()
    private let peakNeedle = CAShapeLayer()
    private var position = 0.0
    private var peak: Double?
    private var colors: (needle: NSColor, peak: NSColor, glow: NSColor)?
    private static let rotation = "transform.rotation.z"

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.masksToBounds = true                                // wskazówka nie wychodzi poza tarczę
        needle.lineWidth = 2.5
        needle.lineCap = .round
        needle.shadowOpacity = 0.6
        needle.shadowRadius = 3
        needle.shadowOffset = .zero
        peakNeedle.lineWidth = 1.5
        peakNeedle.lineCap = .round
        peakNeedle.lineDashPattern = [5, 3]
        peakNeedle.opacity = 0
        for shape in [peakNeedle, needle] {
            shape.fillColor = nil
            layer?.addSublayer(shape)
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) - widok tworzony tylko w kodzie") }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }      // menu i podpowiedź miernika działają pod spodem

    override func layout() {
        super.layout()
        let geo = MeterGeometry(size: bounds.size)
        // oś obrotu w środku łuku; widok ma początek układu na dole, `MeterGeometry` - na górze
        let axis = CGPoint(x: geo.center.x, y: bounds.height - geo.center.y)
        let line = CGMutablePath()
        line.move(to: CGPoint(x: 0, y: geo.radius * 0.5))
        line.addLine(to: CGPoint(x: 0, y: geo.radius + 2))
        withoutAnimation {
            for shape in [peakNeedle, needle] {
                shape.position = axis
                shape.path = line
            }
            needle.setValue(Self.angle(position), forKeyPath: Self.rotation)
            peakNeedle.setValue(Self.angle(peak ?? 0), forKeyPath: Self.rotation)
        }
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        applyColors()
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        let scale = window?.backingScaleFactor ?? 2
        needle.contentsScale = scale
        peakNeedle.contentsScale = scale
    }

    func setColors(needle: NSColor, peak: NSColor, glow: NSColor) {
        colors = (needle, peak, glow)
        applyColors()
    }

    private func applyColors() {
        guard let colors else { return }
        effectiveAppearance.performAsCurrentDrawingAppearance {
            withoutAnimation {
                needle.strokeColor = colors.needle.cgColor
                needle.shadowColor = colors.glow.cgColor
                peakNeedle.strokeColor = colors.peak.cgColor
            }
        }
    }

    func show(position newPosition: Double, peak newPeak: Double?) {
        if abs(newPosition - position) > 0.0005 {
            let spring = CASpringAnimation(keyPath: Self.rotation)
            spring.mass = 1
            spring.stiffness = 180
            spring.damping = 17
            spring.duration = spring.settlingDuration
            position = newPosition
            turn(needle, to: newPosition, with: spring)
        }
        if let newPeak {
            if let peak, abs(newPeak - peak) > 0.0005 {
                let ease = CABasicAnimation(keyPath: Self.rotation)
                ease.duration = 0.35
                ease.timingFunction = CAMediaTimingFunction(name: .easeOut)
                turn(peakNeedle, to: newPeak, with: ease)
            } else if peak == nil {
                peakNeedle.removeAnimation(forKey: "turn")
                withoutAnimation { peakNeedle.setValue(Self.angle(newPeak), forKeyPath: Self.rotation) }
            }
        }
        if (newPeak == nil) != (peak == nil) { peakNeedle.opacity = newPeak == nil ? 0 : 1 }
        peak = newPeak
    }

    /// Od miejsca, w którym wskazówka jest teraz na ekranie - także w trakcie poprzedniego ruchu.
    private func turn(_ shape: CAShapeLayer, to position: Double, with animation: CABasicAnimation) {
        let from = (shape.presentation() ?? shape).value(forKeyPath: Self.rotation)
        withoutAnimation { shape.setValue(Self.angle(position), forKeyPath: Self.rotation) }
        animation.fromValue = from
        animation.toValue = Self.angle(position)
        shape.add(animation, forKey: "turn")
    }

    /// Obrót od pionu w radianach; w prawo - ujemny (początek układu na dole).
    private static func angle(_ position: Double) -> Double {
        -(min(max(position, 0), 1) - 0.5) * MeterGeometry.span * .pi / 180
    }

    private func withoutAnimation(_ change: () -> Void) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        change()
        CATransaction.commit()
    }
}
