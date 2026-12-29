import SwiftUI

// MARK: - Poziom TX i ALC w panelach emisji (RTTY, PSK, SSTV, CW)

/// Suwak „Poziom TX” w dB jak w FT8 (tłumienie 0 … -20 dB) dla emisji, które zapisują poziom liniowo (0,1 … 1).
/// Obok wskaźnik ALC radia z CAT.
struct TXLevelControl: View {
    @Binding var level: Double                 // amplituda 0,1 … 1
    @ObservedObject var cat: CATClient
    /// Suwak i ALC jeden pod drugim (wąskie kolumny, np. SSTV).
    var vertical = false

    private var db: Binding<Double> {
        Binding(get: { (20 * log10(max(0.1, min(1, level))) * 2).rounded() / 2 },
                set: { level = max(0.1, min(1, pow(10, $0 / 20))) })
    }

    var body: some View {
        if vertical {
            VStack(alignment: .leading, spacing: 4) { content }.fixedSize()
        } else {
            HStack(spacing: 6) { content }.fixedSize()
        }
    }

    @ViewBuilder private var content: some View {
        HStack(spacing: 4) {
            Text(L("Poziom TX")).font(.caption).fixedSize()
            Slider(value: db, in: -20...0, step: 0.5).frame(width: 90)
                .wheelAdjust(db, in: -20...0, step: 0.5)
            Text(String(format: "%.1f dB", db.wrappedValue))
                .font(.caption.monospacedDigit()).frame(width: 52, alignment: .trailing)
        }
        .help(L("Poziom dźwięku nadawania: tłumienie 0 … -20 dB. Ustaw tak, żeby ALC prawie nie wychylało przy pełnej mocy. Kółko myszy nad suwakiem: krok 0,5 dB."))
        if !isFM {
            ALCMeterView(meters: cat.meters, transmitting: cat.transmitting)
        } else {
            // w FM ALC stoi w miejscu niezależnie od suwaka - miernik obok niego wyglądał na zepsuty (IC-9700)
            Text(L("FM: poziom TX zmienia dewiację, nie ALC"))
                .font(.caption2).foregroundStyle(.secondary).fixedSize()
                .help(L("W FM moc jest stała, a poziom dźwięku zmienia dewiację. ALC pokazuje wtedy tylko regulację mocy, więc nie nadaje się do ustawiania poziomu. Ustaw go tak, żeby odbiorca nie słyszał zniekształceń."))
        }
    }

    private var isFM: Bool {
        guard let mode = cat.activeMode else { return false }
        return mode == .fm || mode == .fmN || mode == .dataFM
    }
}

/// CW kluczuje klucz radia (CAT albo DTR/RTS) - dźwięk z Maca nie idzie do radia, więc zamiast poziomu audio
/// suwak mocy nadajnika (W) i wskaźnik ALC.
struct CWPowerControl: View {
    @ObservedObject var cat: CATClient
    @State private var watts: Double = 0
    @State private var editing = false

    private var rated: Double { Double(cat.selectedProfile?.ratedPower ?? 100) }

    var body: some View {
        HStack(spacing: 6) {
            HStack(spacing: 4) {
                Text(L("Moc")).font(.caption).fixedSize()
                // bez „step” - przy 100 krokach macOS rysuje gęsty grzebień znaczników
                Slider(value: Binding(get: { watts }, set: { watts = $0.rounded() }), in: 1...max(rated, 2)) { editing in
                    self.editing = editing
                    if !editing { cat.setPower(Int(watts)) }
                }
                .frame(width: 90)
                .wheelAdjust(Binding(get: { watts }, set: { watts = $0; cat.setPower(Int($0)) }),
                             in: 1...max(rated, 2), step: 1)
                Text("\(Int(watts)) W").font(.caption.monospacedDigit()).frame(width: 44, alignment: .trailing)
            }
            .disabled(!cat.isConnected)
            .help(L("Moc nadajnika ustawiana przez CAT (CW kluczuje radio, poziom dźwięku z Maca nie ma znaczenia). Kółko myszy: krok 1 W."))
            ALCMeterView(meters: cat.meters, transmitting: cat.transmitting)
        }
        .fixedSize()
        .onAppear { watts = Double(cat.powerSetting ?? Int(rated)) }
        .onChange(of: cat.powerSetting) { value in
            if let value, !editing { watts = Double(value) }
        }
    }
}
