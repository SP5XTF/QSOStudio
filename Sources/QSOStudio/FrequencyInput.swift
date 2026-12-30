import SwiftUI
import AppKit

/// Wpisywana częstotliwość: „7.074” (MHz), „7074” (kHz), „7074000” (Hz), „7.074.000”, z jednostką lub bez.
enum FrequencyParser {
    static let validRange = 30_000...1_300_000_000

    static func parse(_ input: String) -> Int? {
        var text = input.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: ",", with: ".")
        var unit: String?
        for candidate in ["mhz", "khz", "hz"] where text.hasSuffix(candidate) {
            unit = candidate
            text = String(text.dropLast(candidate.count))
            break
        }
        // Więcej niż jedna kropka (7.074.000) - kropki to separatory tysięcy, wartość w Hz.
        if text.filter({ $0 == "." }).count > 1 {
            text = text.replacingOccurrences(of: ".", with: "")
            if unit == nil { unit = "hz" }
        }
        guard let value = Double(text), value > 0 else { return nil }

        let hz: Double
        switch unit {
        case "mhz": hz = value * 1_000_000
        case "khz": hz = value * 1_000
        case "hz": hz = value
        default:
            // z kropką: do 2000 to MHz (7.074, 144.300, 1296.200), więcej - kHz (14074.5)
            if text.contains("."), value < 2_000 {
                let mhz = Int((value * 1_000_000).rounded())
                if validRange.contains(mhz) { return mhz }
                hz = value * 1_000                                  // 1838.5 -> kHz (160 m)
            }
            else if value < 100 { hz = value * 1_000_000 }          // 7 -> MHz
            else if value < 1_400_000 { hz = value * 1_000 }        // 7074, 144300, 1296200 -> kHz
            else { hz = value }                                     // 7074000, 144300000 -> Hz
        }
        let result = Int(hz.rounded())
        return validRange.contains(result) ? result : nil
    }
}

/// Cyfra wskazana myszą i jej połowa: górna zwiększa, dolna zmniejsza.
private struct HoveredDigit: Equatable {
    let weight: Int
    let up: Bool
}

/// Mały trójkąt nad cyfrą (w górę) albo pod nią (w dół).
private struct DigitArrow: Shape {
    let up: Bool

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: up ? rect.minY : rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX, y: up ? rect.maxY : rect.minY))
        path.addLine(to: CGPoint(x: rect.minX, y: up ? rect.maxY : rect.minY))
        path.closeSubpath()
        return path
    }
}

/// Częstotliwość cyfra po cyfrze: kółko myszy nad cyfrą zmienia ją, a kliknięcie jej górnej / dolnej połowy
/// (strzałki widoczne po najechaniu) zwiększa ją albo zmniejsza o 1.
struct FrequencyDigits: View {
    let hz: Int
    let maxFontSize: CGFloat
    let color: Color
    let enabled: Bool
    let onStep: (_ weight: Int, _ steps: Int) -> Void
    /// Położenie cyfr w polu (pasek radia: środek - pole wpisu jest wyśrodkowane pod cyframi).
    var alignment: Alignment = .leading

    @State private var hovered: HoveredDigit?
    @State private var digitHeight: CGFloat = 0
    /// Grubość cyfr z Konfiguracji → Program: lekkie (jak dotąd), zwykłe albo pogrubione.
    @AppStorage("freq.weight") private var weightSetting = "light"

    var body: some View {
        let characters = Array(hz > 0 ? formatFrequency(hz) : "–.–––.–––")
        let weights = Self.weights(for: characters)
        GeometryReader { geo in
            // Czcionka o stałej szerokości znaku (~0,62 wysokości) - dopasowana do dostępnego miejsca.
            let size = min(maxFontSize, geo.size.width / (CGFloat(characters.count) * 0.62))
            HStack(spacing: 0) {
                ForEach(Array(characters.enumerated()), id: \.offset) { index, character in
                    if hz > 0, let weight = weights[index] {
                        digit(character, weight: weight, size: size)
                    } else {
                        Text(String(character))
                            .font(font(size))
                            .foregroundStyle(color)
                    }
                }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: alignment)
        }
        .frame(height: maxFontSize * 1.2)
    }

    private func font(_ size: CGFloat) -> Font {
        let weight: Font.Weight = weightSetting == "bold" ? .bold : (weightSetting == "regular" ? .regular : .light)
        return .system(size: size, weight: weight, design: .monospaced).italic()
    }

    private func digit(_ character: Character, weight: Int, size: CGFloat) -> some View {
        let half = enabled && hovered?.weight == weight ? hovered?.up : nil
        return Text(String(character))
            .font(font(size))
            .foregroundStyle(color)
            .background(half != nil ? Theme.ink.opacity(0.08) : Color.clear, in: RoundedRectangle(cornerRadius: 4))
            // strzałki mieszczą się w wysokości wiersza nad i pod cyfrą, więc jej nie zasłaniają ani nie przesuwają
            .overlay(alignment: .top) { arrow(up: true, half: half, size: size) }
            .overlay(alignment: .bottom) { arrow(up: false, half: half, size: size) }
            .background(GeometryReader { geo in
                Color.clear
                    .onAppear { digitHeight = geo.size.height }
                    .onChange(of: geo.size.height) { digitHeight = $0 }
            })
            .contentShape(Rectangle())
            .onContinuousHover(coordinateSpace: .local) { phase in
                switch phase {
                case .active(let point):
                    let now = HoveredDigit(weight: weight, up: isUpper(point))
                    if hovered != now { hovered = now }
                case .ended:
                    if hovered?.weight == weight { hovered = nil }
                }
            }
            .gesture(SpatialTapGesture(coordinateSpace: .local).onEnded { tap in
                guard enabled else { return }
                onStep(weight, isUpper(tap.location) ? 1 : -1)
            })
            .overlay(
                ScrollWheelCatcher(enabled: enabled) { steps in onStep(weight, steps) }
                    .allowsHitTesting(false)
            )
    }

    /// Górna połowa cyfry zwiększa, dolna zmniejsza (wszystkie cyfry mają tę samą wysokość).
    private func isUpper(_ point: CGPoint) -> Bool { point.y < digitHeight / 2 }

    /// Strzałka nad / pod cyfrą wskazaną myszą; ta, którą uruchomi kliknięcie, jest wyraźna, druga przygaszona.
    @ViewBuilder
    private func arrow(up: Bool, half: Bool?, size: CGFloat) -> some View {
        if let half {
            DigitArrow(up: up)
                .fill(half == up ? Theme.accent : Theme.accent.opacity(0.35))
                .frame(width: size * 0.36, height: size * 0.15)
                .padding(.vertical, size * 0.03)
                .allowsHitTesting(false)
        }
    }

    /// Waga każdej cyfry (1, 10, 100…) liczona od prawej; kropki nie mają wagi.
    private static func weights(for characters: [Character]) -> [Int?] {
        var result = [Int?](repeating: nil, count: characters.count)
        var weight = 1
        for index in characters.indices.reversed() where characters[index].isNumber {
            result[index] = weight
            weight *= 10
        }
        return result
    }
}

/// Pole ręcznego wpisania częstotliwości pod wyświetlaczem VFO.
struct FrequencyEntryField: View {
    let enabled: Bool
    /// Większe pole (pod częstotliwością na pasku radia).
    var large = false
    let onSet: (Int) -> Void

    @State private var text = ""
    @State private var invalid = false

    var body: some View {
        HStack(spacing: 6) {
            TextField(large ? "MHz" : "7.074 · 144.300", text: $text)
                .textFieldStyle(.roundedBorder)
                .font(.system(size: large ? 16 : 12, design: .monospaced))
                .controlSize(large ? .large : .regular)
                .overlay(RoundedRectangle(cornerRadius: 5).stroke(invalid ? Theme.tx : Color.clear))
                .onSubmit(apply)
                .onChange(of: text) { _ in invalid = false }
            Button(L("Ustaw"), action: apply)
                .buttonStyle(RigButtonStyle(height: large ? 28 : 22, fontSize: large ? 13 : 11))
                .frame(width: large ? 64 : 56)
        }
        .disabled(!enabled)
        .help(L("Częstotliwość w MHz (7.074), kHz (7074) lub Hz (7074000); można dopisać jednostkę."))
    }

    private func apply() {
        guard let hz = FrequencyParser.parse(text) else {
            invalid = !text.isEmpty
            return
        }
        onSet(hz)
        text = ""
        invalid = false
    }
}

/// Przechwytuje kółko myszy nad swoim obszarem (lokalny monitor zdarzeń - nie blokuje kliknięć).
/// Kółko w górę zawsze zwiększa częstotliwość, niezależnie od „naturalnego przewijania”.
struct ScrollWheelCatcher: NSViewRepresentable {
    var enabled: Bool
    /// Skala pozioma: przesunięcie palców w bok też działa (treść idzie za palcami, w lewo - wyższe częstotliwości).
    var horizontal = false
    let onSteps: (Int) -> Void

    func makeNSView(context: Context) -> CatcherView {
        let view = CatcherView()
        view.onSteps = onSteps
        view.enabled = enabled
        view.horizontal = horizontal
        return view
    }

    func updateNSView(_ view: CatcherView, context: Context) {
        view.onSteps = onSteps
        view.enabled = enabled
        view.horizontal = horizontal
    }

    static func dismantleNSView(_ view: CatcherView, coordinator: ()) {
        view.removeMonitor()
    }

    final class CatcherView: NSView {
        var onSteps: ((Int) -> Void)?
        var enabled = true
        var horizontal = false
        private var monitor: Any?
        private var accumulated: CGFloat = 0

        override func hitTest(_ point: NSPoint) -> NSView? { nil }   // kliknięcia przechodzą dalej

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            removeMonitor()
            guard window != nil else { return }
            monitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
                guard let self, self.enabled, let window = self.window, event.window === window else { return event }
                let point = self.convert(event.locationInWindow, from: nil)
                guard self.bounds.contains(point) else { return event }
                self.handle(event)
                return nil      // zdarzenie obsłużone - okno pod spodem się nie przewija
            }
        }

        func removeMonitor() {
            if let monitor { NSEvent.removeMonitor(monitor) }
            monitor = nil
        }


        private func handle(_ event: NSEvent) {
            // Bezwładność gładzika po oderwaniu palców pomijamy - strojenie tylko „pod palcem”.
            guard event.momentumPhase == [] else { return }
            var delta = event.scrollingDeltaY
            if event.isDirectionInvertedFromDevice { delta = -delta }
            if horizontal, abs(event.scrollingDeltaX) > abs(event.scrollingDeltaY) { delta = -event.scrollingDeltaX }
            if event.hasPreciseScrollingDeltas {
                // Gładzik / Magic Mouse: płynne wartości - krok co 12 punktów przesunięcia.
                accumulated += delta
                let steps = Int(accumulated / 12)
                if steps != 0 {
                    accumulated -= CGFloat(steps) * 12
                    onSteps?(steps)
                }
                if event.phase == .ended || event.phase == .cancelled { accumulated = 0 }
            } else {
                // Zwykłe kółko: każdy „ząbek” to co najmniej jeden krok.
                if delta > 0 { onSteps?(max(1, Int(delta.rounded()))) }
                if delta < 0 { onSteps?(min(-1, Int(delta.rounded()))) }
            }
        }
    }
}

// MARK: - Suwak z kółkiem myszy

extension View {
    /// Kółko myszy (albo gładzik) nad suwakiem zmienia wartość o `step` na ząbek - jak w WSJT-X.
    func wheelAdjust(_ value: Binding<Double>, in range: ClosedRange<Double>, step: Double) -> some View {
        overlay(ScrollWheelCatcher(enabled: true) { steps in
            value.wrappedValue = min(range.upperBound, max(range.lowerBound, value.wrappedValue + Double(steps) * step))
        })
    }
}

// MARK: - Układ zawijający

/// Elementy w rzędzie, a gdy się nie mieszczą - w kolejnych rzędach (jak tekst). Do pasków narzędzi w wąskich oknach.
struct WrapLayout: Layout {
    var spacing: CGFloat = 8
    var lineSpacing: CGFloat = 6
    /// Wyrównanie elementów w wierszu: środek (domyślnie) albo dół (pola formularza z etykietami różnej wysokości).
    var bottomAligned = false

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, lineHeight: CGFloat = 0, widest: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0, x + size.width > maxWidth {
                y += lineHeight + lineSpacing
                x = 0
                lineHeight = 0
            }
            x += size.width + spacing
            widest = max(widest, x - spacing)
            lineHeight = max(lineHeight, size.height)
        }
        return CGSize(width: proposal.width ?? widest, height: y + lineHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, lineHeight: CGFloat = 0
        var line: [(LayoutSubview, CGSize, CGFloat)] = []
        func flush() {
            for (view, size, px) in line {
                let dy = bottomAligned ? lineHeight - size.height : (lineHeight - size.height) / 2
                view.place(at: CGPoint(x: px, y: y + dy), proposal: ProposedViewSize(size))
            }
            line.removeAll()
        }
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.maxX {
                flush()
                y += lineHeight + lineSpacing
                x = bounds.minX
                lineHeight = 0
            }
            line.append((view, size, x))
            x += size.width + spacing
            lineHeight = max(lineHeight, size.height)
        }
        flush()
    }
}
