import SwiftUI

// MARK: - Panel „Klucznik głosowy”

struct VoiceKeyerPanel: View {
    @ObservedObject var keyer: VoiceKeyer
    @ObservedObject var audio: AudioManager
    @ObservedObject var cat: CATClient
    let txArmed: Bool
    @State private var editing: Int?
    @State private var editText = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Text(L("KLUCZNIK GŁOSOWY")).font(.caption.bold()).foregroundStyle(Theme.header)
                Spacer()
                HStack(spacing: 4) {
                    Text(L("Poziom TX")).font(.caption)
                    Slider(value: $keyer.txAttenuationDB, in: -30...0, step: 0.5).frame(width: 90)
                        .wheelAdjust($keyer.txAttenuationDB, in: -30...0, step: 0.5)
                    Text(String(format: "%.1f dB", keyer.txAttenuationDB))
                        .font(.caption.monospacedDigit()).frame(width: 52, alignment: .trailing)
                }
                .help(L("Poziom komunikatu do radia. Ustaw tak, żeby ALC przy szczytach mowy tylko lekko wychylało."))
                ALCMeterView(meters: cat.meters, transmitting: cat.transmitting)
                Toggle(L("Podsłuch"), isOn: $keyer.monitor)
                    .help(L("Nadawany komunikat słychać też w głośnikach Maca"))
            }
            .controlSize(.small)

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 10)], spacing: 10) {
                ForEach(keyer.slots) { slot in slotCard(slot) }
            }

            HStack(spacing: 12) {
                Button(role: .destructive) { keyer.stop() } label: { Label(L("Stop"), systemImage: "stop.fill") }
                    .keyboardShortcut(.escape, modifiers: [])
                    .disabled(keyer.playingSlot == nil && !keyer.repeating)
                Stepper(L("Powtarzanie co {1} s", Int(keyer.repeatInterval)), value: $keyer.repeatInterval, in: 1...30)
                    .help(L("Przerwa między powtórzeniami komunikatu (przycisk ↻ przy pamięci)"))
                Spacer()
                if keyer.recordingSlot != nil {
                    ProgressView(value: Double(min(keyer.inputLevel, 1))).frame(width: 100)
                        .help(L("Poziom mikrofonu"))
                }
                Text(keyer.status).font(.caption).foregroundStyle(.secondary).lineLimit(2)
            }
            .controlSize(.small)

            Text(L("Nagrywanie: mikrofon z zakładki AUDIO („Mikrofon (TX)”). Nadawanie: dźwięk do „Do radia (TX)” i PTT przez CAT. W radiu źródłem modulacji SSB musi być wejście USB / tylne (np. Yaesu „SSB MOD SOURCE = REAR”, Icom „DATA OFF MOD = USB”). Skróty: ⌥1…⌥6 nadaje pamięć, Esc zatrzymuje."))
                .font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        .padding(10)
        .onAppear { keyer.attach(audio: audio, cat: cat) }
        .onChange(of: txArmed) { armed in if !armed { keyer.stop() } }
    }

    private func slotCard(_ slot: VoiceKeyer.Slot) -> some View {
        let recording = keyer.recordingSlot == slot.id
        let playing = keyer.playingSlot == slot.id
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("⌥\(slot.id)").font(.caption.monospaced()).foregroundStyle(.secondary)
                if editing == slot.id {
                    TextField("", text: $editText, onCommit: {
                        keyer.rename(slot.id, editText)
                        editing = nil
                    })
                    .textFieldStyle(.roundedBorder)
                } else {
                    Text(slot.label).font(.headline)
                        .onTapGesture(count: 2) { editText = slot.label; editing = slot.id }
                        .help(L("Dwuklik - zmiana nazwy"))
                }
                Spacer()
                Text(slot.duration.map { String(format: "%.1f s", $0) } ?? L("pusta"))
                    .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
            }
            HStack(spacing: 6) {
                Button {
                    keyer.transmit(slot.id, armed: txArmed)
                } label: {
                    Label(playing ? L("Stop") : L("Nadaj"), systemImage: playing ? "stop.fill" : "play.fill")
                        .frame(minWidth: 60)
                }
                .keyboardShortcut(KeyEquivalent(Character("\(slot.id)")), modifiers: .option)
                .tint(playing ? Color.red : nil)
                .buttonStyle(.borderedProminent)
                .disabled(slot.duration == nil || recording || (!txArmed && !playing))
                Button { keyer.transmit(slot.id, armed: txArmed, repeat: true) } label: { Image(systemName: "repeat") }
                    .help(L("Nadawaj w kółko (CQ) z przerwą - Stop albo Esc kończy"))
                    .disabled(slot.duration == nil || recording || !txArmed || keyer.playingSlot != nil)
                Button { keyer.toggleRecording(slot.id) } label: {
                    Image(systemName: recording ? "stop.circle.fill" : "record.circle")
                        .foregroundStyle(recording ? .red : .primary)
                }
                .help(recording ? L("Zakończ nagrywanie") : L("Nagraj komunikat z mikrofonu"))
                .disabled(keyer.transmitting || (keyer.recordingSlot != nil && !recording))
                Button { keyer.preview(slot.id) } label: { Image(systemName: "speaker.wave.2") }
                    .help(L("Odsłuchaj w Macu (bez nadawania)"))
                    .disabled(slot.duration == nil || recording)
                Menu {
                    Button(L("Zmień nazwę")) { editText = slot.label; editing = slot.id }
                    Button(L("Usuń nagranie"), role: .destructive) { keyer.delete(slot.id) }
                        .disabled(slot.duration == nil)
                } label: { Image(systemName: "ellipsis.circle") }
                .menuStyle(.borderlessButton)
                .frame(width: 30)
            }
            .controlSize(.small)
        }
        .padding(8)
        .background(RoundedRectangle(cornerRadius: 8).fill(playing ? Color.red.opacity(0.12) : Color.primary.opacity(0.04)))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(recording ? Color.red : Color.clear, lineWidth: 1.5))
    }
}
