import SwiftUI
import AppKit

/// Zakładka JS8 (etap 1 - odbiór): wiadomości złożone z ramek, słyszane stacje, pasma, prędkości, widmo i dziennik.
struct JS8View: View {
    @ObservedObject var js8: JS8Manager
    let ft8: FT8Manager                       // tylko ustawienia PSKReporter
    @ObservedObject var audio: AudioManager
    @ObservedObject var cat: CATClient
    @EnvironmentObject private var logbook: LogbookStore
    @State private var picked: ModeLogPrefill?

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            messagePanel
            Divider()
            stationPanel.frame(width: 330)
            Divider()
            ScrollView { tuningPanel.padding(.trailing, 8) }.frame(width: 290)
            Divider()
            ScrollView { ModeLogPanel(presetLabel: "JS8", cat: cat, prefill: picked).padding(.trailing, 8) }.frame(width: 290)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .clipped()
        .onAppear { audio.setSpectrumNeeded("js8", true); js8.setPanelVisible(true) }
        .onDisappear { audio.setSpectrumNeeded("js8", false); js8.setPanelVisible(false) }
    }

    /// Kliknięcie w stację: znak i lokator do panelu dziennika obok i do karty stacji.
    private func pick(_ call: String) {
        guard JS8Assembler.isCallsign(call) else { return }
        picked = ModeLogPrefill(call: call, grid: js8.grid(of: call))
        logbook.prefill(call)
    }

    // MARK: - Wiadomości

    private var messagePanel: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                Text(L("WIADOMOŚCI")).font(.caption.bold()).foregroundStyle(Theme.header)
                Toggle(L("Dekodowanie"), isOn: $js8.enabled)
                Toggle(L("Ukryj heartbeat"), isOn: $js8.hideHeartbeats)
                    .help(L("Ukrywa wywołania HB i automatyczne odpowiedzi na nie. Wiadomości do Ciebie widać zawsze."))
                if let f = js8.selectedFreq {
                    Button { js8.selectedFreq = nil } label: {
                        Label(L("Tylko {1} Hz", Int(f.rounded())), systemImage: "xmark.circle")
                    }
                    .help(L("Pokaż wiadomości ze wszystkich częstotliwości"))
                }
                Spacer()
            }
            .controlSize(.small)
            messageList
            HStack(spacing: 8) {
                Button(L("Wyczyść")) { js8.clear() }
                Button(L("Kopiuj")) { js8.copyMessages() }
                Spacer()
                statusText
            }
            .controlSize(.small)
        }
        .frame(minWidth: 260)
    }

    private var messageList: some View {
        let list = js8.shownMessages
        return ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(list) { message in
                        JS8MessageRow(message: message, toMe: js8.isToMe(message))
                            .id(message.id)
                            .contentShape(Rectangle())
                            .onTapGesture { pick(message.from) }
                            .contextMenu {
                                Button(L("Tylko {1} Hz", Int(message.freq.rounded()))) { js8.selectedFreq = message.freq }
                                Button(L("Kopiuj")) {
                                    NSPasteboard.general.clearContents()
                                    NSPasteboard.general.setString(message.text, forType: .string)
                                }
                            }
                    }
                }
                .padding(4)
            }
            .background(Theme.well.opacity(0.35), in: RoundedRectangle(cornerRadius: 4))
            .overlay {
                if list.isEmpty {
                    Text(js8.enabled ? L("Wiadomości pojawią się po pierwszym pełnym cyklu.") : L("Dekodowanie wyłączone"))
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .onAppear {
                guard let last = list.last?.id else { return }
                DispatchQueue.main.async { proxy.scrollTo(last, anchor: .bottom) }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { proxy.scrollTo(last, anchor: .bottom) }
            }
            .onChange(of: list.last?.id) { last in
                if let last { proxy.scrollTo(last, anchor: .bottom) }
            }
        }
    }

    /// Co przeszkadza w odbiorze - z przyciskiem, który to naprawia.
    @ViewBuilder
    private var statusText: some View {
        if !audio.listening {
            Text(L("Dekoder potrzebuje dźwięku z radia.")).font(.caption).foregroundStyle(Theme.warn)
            Button(L("Włącz odsłuch")) { audio.toggleListening() }
        } else if cat.isConnected, let target = js8.dialFrequency(sameBandAs: cat.activeFreq),
                  abs(target - cat.activeFreq) > 500 {
            Text(L("Radio poza częstotliwością JS8")).font(.caption).foregroundStyle(Theme.warn)
            Button(L("Ustaw {1} MHz", String(format: "%.3f", Double(target) / 1_000_000))) { js8.tune(to: target) }
        } else if cat.isConnected, !cat.inDigitalMode {
            Text(L("Radio w trybie {1}", cat.modeName)).font(.caption).foregroundStyle(Theme.warn)
            Button(L("Ustaw radio: {1}", cat.digitalModeName)) { js8.setRadioDataU() }
        }
    }

    // MARK: - Stacje

    private var stationPanel: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(L("SŁYSZANE STACJE ({1})", js8.stations.count)).font(.caption.bold()).foregroundStyle(Theme.header)
                Spacer()
            }
            stationHeader
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(js8.stations) { station in
                        stationRow(station)
                            .contentShape(Rectangle())
                            .onTapGesture { pick(station.call) }
                            .contextMenu {
                                Button(L("Tylko {1} Hz", Int(station.freq.rounded()))) { js8.selectedFreq = station.freq }
                            }
                    }
                }
                .padding(4)
            }
            .background(Theme.well.opacity(0.35), in: RoundedRectangle(cornerRadius: 4))
        }
    }

    private var stationHeader: some View {
        HStack(spacing: 0) {
            Text("UTC").frame(width: 42, alignment: .leading)
            Text(L("Znak")).frame(width: 84, alignment: .leading)
            Text("dB").frame(width: 30, alignment: .trailing)
            Text("Hz").frame(width: 42, alignment: .trailing)
            Text("km").frame(width: 50, alignment: .trailing)
            Text(L("Lokator")).padding(.leading, 8)
            Spacer(minLength: 0)
        }
        .font(.system(size: 10, weight: .semibold, design: .monospaced))
        .foregroundStyle(.secondary)
        .padding(.horizontal, 4)
    }

    private func stationRow(_ s: JS8Station) -> some View {
        HStack(spacing: 0) {
            Text(String(JS8Manager.time.string(from: s.last).prefix(5))).frame(width: 42, alignment: .leading)
            Text(s.call).bold().lineLimit(1).frame(width: 84, alignment: .leading)
            Text("\(s.snr)").frame(width: 30, alignment: .trailing)
            Text("\(Int(s.freq.rounded()))").frame(width: 42, alignment: .trailing)
            Text(js8.distanceText(s)).foregroundStyle(.secondary).frame(width: 50, alignment: .trailing)
            Text(s.grid).lineLimit(1).padding(.leading, 8)
            Spacer(minLength: 0)
        }
        .font(.system(size: 11, design: .monospaced))
        .foregroundStyle(Theme.text)
        .padding(.vertical, 1)
        .help(js8.country(of: s.call))
    }

    // MARK: - Pasma, prędkości, widmo

    private var tuningPanel: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(L("PASMA JS8")).font(.caption.bold()).foregroundStyle(Theme.header)
            ColumnGrid(JS8Speed.dialFrequencies, id: \.self, columns: 4, spacing: 4) { hz in
                Button(LogFrequency.band(for: hz) ?? "") { js8.tune(to: hz) }
                    .buttonStyle(RigButtonStyle(selected: abs(cat.activeFreq - hz) < 500, height: 20, fontSize: 10))
                    .disabled(!cat.isConnected)
                    .help(L("{1} MHz, {2}", String(format: "%.3f", Double(hz) / 1_000_000), cat.digitalModeName))
            }
            Text(L("PRĘDKOŚCI")).font(.caption.bold()).foregroundStyle(Theme.header)
            ColumnGrid(JS8Speed.allCases, id: \.self, columns: 3, spacing: 4) { speed in
                Toggle(speed.name, isOn: Binding(get: { js8.speeds.contains(speed) },
                                                 set: { on in
                                                     if on { js8.speeds.insert(speed) } else { js8.speeds.remove(speed) }
                                                 }))
                    .help(L("Cykl {1} s, szerokość sygnału {2} Hz", Int(speed.period), Int(speed.bandwidth)))
            }
            .controlSize(.small)
            Text(L("Wszystkie zaznaczone prędkości są dekodowane naraz. Większość stacji używa Normal, a Ultra spotyka się rzadko."))
                .font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Text(L("WIDMO")).font(.caption.bold()).foregroundStyle(Theme.header)
            spectrum
            Toggle(L("Dekoduj także przy zamkniętym panelu"), isOn: $js8.inBackground).controlSize(.small)
                .help(L("Program zbiera wiadomości i stacje JS8, gdy pracujesz w innym panelu. Zwiększa zużycie procesora."))
            PSKReporterControl(ft8: ft8, psk: ft8.psk).controlSize(.small)
            Text(L("Na razie sam odbiór. Zegar Maca musi zgadzać się z UTC co do ok. 1 s, jak w FT8."))
                .font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }

    private var spectrum: some View {
        GeometryReader { geo in
            let maxHz = max(1, Double(audio.spectrum.maxHz))
            ZStack(alignment: .topLeading) {
                ScopeRenderView(frames: audio.spectrum.frames, traceHeight: 60, color: NSColor.systemTeal)
                if let f = js8.selectedFreq {
                    Rectangle().fill(Theme.tx).frame(width: 2, height: geo.size.height)
                        .position(x: geo.size.width * CGFloat(f / maxHz), y: geo.size.height / 2)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { location in
                // lewy brzeg sygnału to częstotliwość stacji - wybierz najbliższą słyszaną, a gdy jej nie ma, to miejsce
                let hz = Double(location.x / max(geo.size.width, 1)) * maxHz
                let near = js8.stations.filter { hz >= $0.freq - 15 && hz <= $0.freq + $0.speed.bandwidth + 15 }
                js8.selectedFreq = near.first?.freq ?? hz
            }
        }
        .frame(height: 130)
        .clipShape(RoundedRectangle(cornerRadius: 4))
        .darkSurface()
        .help(L("Kliknij w sygnał, aby zobaczyć tylko wiadomości z tej częstotliwości"))
    }
}

/// Wiersz wiadomości: czas początku, siła, częstotliwość, prędkość i tekst.
struct JS8MessageRow: View {
    let message: JS8Message
    let toMe: Bool

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            Text(JS8Manager.time.string(from: message.start)).frame(width: 62, alignment: .leading)
            Text("\(message.snr)").frame(width: 30, alignment: .trailing)
            Text("\(Int(message.freq.rounded()))").frame(width: 42, alignment: .trailing)
            Text(message.speed.letter).foregroundStyle(.secondary).frame(width: 20)
            Text(message.text + ending)
                .foregroundStyle(color)
                .fontWeight(toMe ? .bold : .regular)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(.system(size: 12, design: .monospaced))
        .foregroundStyle(Theme.text)
        .opacity(message.lowQuality ? 0.55 : 1)
        .padding(.vertical, 1)
        .padding(.horizontal, 2)
        .background(toMe ? Theme.warn.opacity(0.18) : Color.clear, in: RoundedRectangle(cornerRadius: 3))
        .help(help)
    }

    /// „♢” kończy wiadomość jak w JS8Call; „…” - dalszy ciąg w następnym cyklu.
    private var ending: String {
        switch message.state {
        case .complete: return " ♢"
        case .receiving: return " …"
        case .broken: return ""
        }
    }

    private var color: Color {
        if message.isCQ { return Theme.ok }
        return message.isHeartbeat || message.command == "HEARTBEAT SNR" ? Color.secondary : Theme.text
    }

    private var help: String {
        var parts = [L("{1}, DT {2} s, ramek: {3}", message.speed.name, String(format: "%+.1f", message.dt), message.frames)]
        if message.checksum == .ok { parts.append(L("suma kontrolna zgodna")) }
        if message.checksum == .bad { parts.append(L("suma kontrolna się nie zgadza - tekst może mieć błędy")) }
        if message.state == .broken { parts.append(L("bez zakończenia")) }
        if message.hasGaps { parts.append(L("brakuje fragmentu („…”)")) }
        if message.lowQuality { parts.append(L("odbiór niepewny")) }
        return parts.joined(separator: " · ")
    }
}
