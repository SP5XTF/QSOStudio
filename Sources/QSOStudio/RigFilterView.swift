import SwiftUI

/// WIDTH i SHIFT radia na pasku pod pasmami (FT-710). Suwaki pokazują też zmiany zrobione gałkami na radiu.
struct RigFilterBar: View {
    @ObservedObject var rig: RigController
    @ObservedObject var filter: RigFilterControl

    private var widths: [Int]? { rig.rigMode.flatMap(RigFilter.widths) }

    var body: some View {
        if let widths, let mode = rig.rigMode {
            WrapLayout(spacing: 14, lineSpacing: 4) {
                width(widths, mode)
                shift
                Button(L("Normalny")) { filter.normal() }
                    .buttonStyle(RigButtonStyle(height: 20, fontSize: 11))
                    .fixedSize()
                    .disabled(filter.isNormal)
                    .help(L("Zwykła szerokość ({1} Hz) i SHIFT 0", RigFilter.hz(RigFilter.normalCode(mode), mode) ?? 0))
            }
            .font(.system(size: 11, design: .monospaced))
            .disabled(rig.transmitting)
        } else {
            Text(L("WIDTH i SHIFT: w AM i FM szerokość jest stała"))
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(height: 20)
        }
    }

    private func width(_ widths: [Int], _ mode: RigMode) -> some View {
        let value = Binding(get: { Double(position(mode)) }, set: { filter.setCode(Int($0.rounded())) })
        let range = 1...Double(widths.count)
        let narrowed = position(mode) < RigFilter.normalCode(mode)
        return HStack(spacing: 6) {
            Text(verbatim: "WIDTH").foregroundStyle(.secondary)
            Slider(value: value, in: range).frame(width: 130).wheelAdjust(value, in: range, step: 1)
            Text(verbatim: filter.code.map { RigFilter.hz($0, mode).map { "\($0) Hz" } ?? L("domyślna") } ?? "–")
                .foregroundStyle(narrowed ? Theme.warn : Theme.text)
                .frame(width: 62, alignment: .trailing)
        }
        .fixedSize()
        .disabled(filter.code == nil)
        .help(L("Szerokość filtra w radiu. Węższy filtr odcina stację nadającą obok, zanim radio ściszy przez nią całą resztę. Kółko myszy: krok filtra."))
    }

    private var shift: some View {
        let value = Binding(get: { Double(filter.shift ?? 0) }, set: { filter.setShift($0) })
        let range = Double(RigFilter.shiftRange.lowerBound)...Double(RigFilter.shiftRange.upperBound)
        return HStack(spacing: 6) {
            Text(verbatim: "SHIFT").foregroundStyle(.secondary)
            Slider(value: value, in: range).frame(width: 130).wheelAdjust(value, in: range, step: 20)
            Text(verbatim: filter.shift.map { $0 > 0 ? "+\($0) Hz" : "\($0) Hz" } ?? "–")
                .foregroundStyle((filter.shift ?? 0) != 0 ? Theme.warn : Theme.text)
                .frame(width: 62, alignment: .trailing)
        }
        .fixedSize()
        .disabled(filter.shift == nil)
        .help(L("Przesunięcie filtra w radiu bez zmiany częstotliwości, najwyżej ±1200 Hz. Przesuwaj w tę stronę, w którą zakłócenie słabnie. Kółko myszy: krok 20 Hz."))
    }

    /// Numer 00 (domyślna radia): suwak stoi na zwykłej szerokości.
    private func position(_ mode: RigMode) -> Int {
        guard let code = filter.code, code > 0 else { return RigFilter.normalCode(mode) }
        return code
    }
}
