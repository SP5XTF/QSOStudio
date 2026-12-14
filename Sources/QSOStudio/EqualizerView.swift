import SwiftUI

/// Korektor (EQ) odsłuchu w zakładce AUDIO: gotowe ustawienia, wykres charakterystyki, 8 suwaków.
struct EqualizerView: View {
    @ObservedObject var audio: AudioManager

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                Toggle(L("Korektor (EQ)"), isOn: $audio.eqEnabled)
                    .font(.callout.bold())
                Picker("", selection: $audio.eqPreset) {
                    ForEach(EQPreset.allCases.filter { $0 != .custom || audio.eqPreset == .custom }) { preset in
                        Text(preset.name).tag(preset)
                    }
                }
                .labelsHidden()
                .frame(width: 190)
                responseCurve
                    .frame(width: 190, height: 70)
                Text(L("Całość ściszana o największe podbicie - korektor nie przesterowuje."))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .frame(width: 190, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(alignment: .bottom, spacing: 4) {
                ForEach(AudioEqualizer.bands.indices, id: \.self) { index in
                    bandSlider(index)
                }
            }
            .fixedSize()
            .disabled(!audio.eqEnabled)
            .opacity(audio.eqEnabled ? 1 : 0.5)
        }
    }

    private func bandSlider(_ index: Int) -> some View {
        EQBandColumn(hz: AudioEqualizer.bands[index].hz,
                     value: Binding(get: { audio.eqGains[index] },
                                    set: { audio.eqGains[index] = ($0 * 2).rounded() / 2 }),   // krok 0,5 dB
                     enabled: audio.eqEnabled, tint: Theme.accent)
    }

    /// Charakterystyka całego korektora 80 Hz … 5 kHz (skala logarytmiczna), ±12 dB.
    private var responseCurve: some View {
        EQResponseCurve(values: AudioEqualizer.response(audio.eqGains, at: AudioEqualizer.responseGrid),
                        enabled: audio.eqEnabled, tint: Theme.accent)
    }
}

/// Kolumna pasma korektora: wartość dB, suwak pionowy, częstotliwość. Stała szerokość i napisy w jednej linii -
/// wcześniej w ciasnym oknie wartości i częstotliwości łamały się pionowo („+ / 0 / . / 0”).
struct EQBandColumn: View {
    let hz: Double
    @Binding var value: Double
    let enabled: Bool
    let tint: Color

    var body: some View {
        VStack(spacing: 3) {
            Text(String(format: "%+.1f", value))
                .font(.system(size: 9, weight: value == 0 ? .regular : .semibold).monospacedDigit())
                .foregroundStyle(value == 0 ? Color.secondary : tint)
                .lineLimit(1)
                .fixedSize()
            // własny suwak pionowy - obrócony systemowy Slider macOS nie jest rysowany
            VerticalSlider(value: $value, range: -12...12, enabled: enabled, tint: tint)
                .frame(width: 26, height: 110)
            Text(hz >= 1000 ? String(format: "%.1fk", hz / 1000) : "\(Int(hz))")
                .font(.system(size: 9).monospacedDigit())
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .fixedSize()
        }
        .frame(width: 30)
    }
}

/// Wykres charakterystyki korektora (±12 dB): siatka co 6 dB, linia zera, krzywa z delikatnym wypełnieniem.
/// Kolory z systemu - czytelne w jasnym i ciemnym wyglądzie (wcześniej szary prostokąt w jasnym wyglądzie).
struct EQResponseCurve: View {
    let values: [Double]
    let enabled: Bool
    let tint: Color

    var body: some View {
        Canvas { context, size in
            guard values.count > 1 else { return }
            let y = { (db: Double) in size.height / 2 - CGFloat(max(min(db, 12), -12) / 12) * (size.height / 2 - 3) }
            for db in [-6.0, 6.0] {
                var line = Path()
                line.move(to: CGPoint(x: 0, y: y(db)))
                line.addLine(to: CGPoint(x: size.width, y: y(db)))
                context.stroke(line, with: .color(.primary.opacity(0.08)), style: StrokeStyle(lineWidth: 1, dash: [2, 3]))
            }
            var zero = Path()
            zero.move(to: CGPoint(x: 0, y: y(0)))
            zero.addLine(to: CGPoint(x: size.width, y: y(0)))
            context.stroke(zero, with: .color(.primary.opacity(0.25)), lineWidth: 1)
            var curve = Path()
            for (i, db) in values.enumerated() {
                let point = CGPoint(x: size.width * CGFloat(i) / CGFloat(values.count - 1), y: y(db))
                if i == 0 { curve.move(to: point) } else { curve.addLine(to: point) }
            }
            var fill = curve
            fill.addLine(to: CGPoint(x: size.width, y: y(0)))
            fill.addLine(to: CGPoint(x: 0, y: y(0)))
            fill.closeSubpath()
            let color = enabled ? tint : Color.secondary
            context.fill(fill, with: .color(color.opacity(0.15)))
            context.stroke(curve, with: .color(color), lineWidth: 1.5)
        }
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 5))
        .overlay(RoundedRectangle(cornerRadius: 5).stroke(Color.primary.opacity(0.12), lineWidth: 1))
    }
}

/// Suwak pionowy: ścieżka z wypełnieniem od zera, gałka przeciągana myszą,
/// podwójne kliknięcie = 0, kółko myszy = ±0,5 dB.
struct VerticalSlider: View {
    @Binding var value: Double
    let range: ClosedRange<Double>
    var enabled = true
    var tint: Color = Theme.accent

    var body: some View {
        GeometryReader { geo in
            let h = geo.size.height, knob: CGFloat = 12
            let usable = h - knob
            let fraction = (value - range.lowerBound) / (range.upperBound - range.lowerBound)
            let zeroFraction = (0 - range.lowerBound) / (range.upperBound - range.lowerBound)
            let y = knob / 2 + usable * CGFloat(1 - fraction)
            let zeroY = knob / 2 + usable * CGFloat(1 - zeroFraction)
            ZStack(alignment: .top) {
                // kolory z systemu - ścieżka i gałka widoczne także w jasnym wyglądzie
                RoundedRectangle(cornerRadius: 2)
                    .fill(Color.primary.opacity(0.15))
                    .frame(width: 4)
                    .frame(maxWidth: .infinity)
                RoundedRectangle(cornerRadius: 2)                   // wypełnienie od zera do wartości
                    .fill(enabled ? tint : Color.secondary)
                    .frame(width: 4, height: abs(y - zeroY))
                    .offset(y: min(y, zeroY))
                    .frame(maxWidth: .infinity, alignment: .center)
                Rectangle()                                         // znacznik zera
                    .fill(Color.primary.opacity(0.35))
                    .frame(width: 14, height: 1)
                    .offset(y: zeroY)
                Circle()
                    .fill(Color(nsColor: .controlColor))
                    .overlay(Circle().stroke(enabled ? tint.opacity(0.9) : Color.secondary.opacity(0.6), lineWidth: 1.5))
                    .frame(width: knob, height: knob)
                    .shadow(color: .black.opacity(0.25), radius: 1, y: 0.5)
                    .offset(y: y - knob / 2)
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                guard enabled else { return }
                let f = 1 - Double((drag.location.y - knob / 2) / usable)
                value = min(max(range.lowerBound + f * (range.upperBound - range.lowerBound), range.lowerBound), range.upperBound)
            })
            .onTapGesture(count: 2) { if enabled { value = 0 } }
            .background(ScrollWheelCatcher(enabled: enabled) { steps in
                value = min(max(value + 0.5 * Double(steps), range.lowerBound), range.upperBound)
            })
        }
        .help(L("Przeciągnij; podwójne kliknięcie = 0 dB; kółko myszy = ±0,5 dB"))
    }
}

/// Korektor nadawania (zakładka AUDIO): 12 pasm 60…3300 Hz, gotowe ustawienia, wykres. Mikrofon Maca
/// i mikrofon panelu zdalnego → radio (USB). Kolor TX (czerwony), żeby nie mylić z korektorem odsłuchu.
struct TXEqualizerView: View {
    @ObservedObject var audio: AudioManager

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                Toggle(L("Korektor nadawania (TX)"), isOn: $audio.txEQEnabled)
                    .font(.callout.bold())
                Picker("", selection: $audio.txEQPreset) {
                    ForEach(TXEQPreset.allCases.filter { $0 != .custom || audio.txEQPreset == .custom }) { preset in
                        Text(preset.name).tag(preset)
                    }
                }
                .labelsHidden()
                .frame(width: 190)
                responseCurve
                    .frame(width: 190, height: 70)
                Text(L("Mikrofon Maca i mikrofon panelu zdalnego → radio (USB). Zmienia barwę, nie głośność - poziom ustaw MIC GAIN w radiu; w radiu zacznij od płaskiego korektora mikrofonu."))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .frame(width: 190, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(alignment: .bottom, spacing: 4) {
                ForEach(TXEqualizer.bands.indices, id: \.self) { index in
                    bandSlider(index)
                }
            }
            .fixedSize()
            .disabled(!audio.txEQEnabled)
            .opacity(audio.txEQEnabled ? 1 : 0.5)
        }
    }

    private func bandSlider(_ index: Int) -> some View {
        EQBandColumn(hz: TXEqualizer.bands[index].hz,
                     value: Binding(get: { audio.txEQGains[index] },
                                    set: { audio.txEQGains[index] = ($0 * 2).rounded() / 2 }),   // krok 0,5 dB
                     enabled: audio.txEQEnabled, tint: Theme.tx)
    }

    /// Charakterystyka 40 Hz … 4,5 kHz (skala logarytmiczna), ±12 dB.
    private var responseCurve: some View {
        EQResponseCurve(values: TXEqualizer.response(audio.txEQGains, at: TXEqualizer.responseGrid),
                        enabled: audio.txEQEnabled, tint: Theme.tx)
    }
}
