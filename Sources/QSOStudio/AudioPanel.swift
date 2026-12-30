import SwiftUI
import CoreAudio

/// Ustawienia audio USB radia: urządzenia RX/TX, odsłuch, nadawanie dźwięku z Maca, redukcja szumu,
/// korektory, APF. Te same dla każdego radia z kodekiem USB (Yaesu, Icom, Kenwood…) albo z interfejsem audio.
struct AudioSettingsView: View {
    @ObservedObject var audio: AudioManager

    var body: some View {
        GroupBox(L("Audio USB")) {
            VStack(alignment: .leading, spacing: 10) {
                Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 6) {
                    // zmiana urządzeń w trakcie odsłuchu - tory dźwięku startują od nowa same (wcześniej trzeba
                    // było zatrzymać odsłuch)
                    GridRow {
                        devicePicker(L("Z radia (RX)"), selection: Binding(
                            get: { audio.radioIn }, set: { audio.selectRadioInput($0); audio.saveSettings() }), devices: audio.inputs)
                        devicePicker(L("Głośniki / słuchawki"), selection: Binding(
                            get: { audio.speakerOut }, set: { audio.selectSpeaker($0) }), devices: audio.outputs)
                    }
                    GridRow {
                        devicePicker(L("Mikrofon (TX)"), selection: Binding(
                            get: { audio.micIn }, set: { audio.selectMic($0) }), devices: audio.inputs)
                            .disabled(audio.listening)
                        devicePicker(L("Do radia (TX)"), selection: Binding(
                            get: { audio.radioOut }, set: { audio.selectRadioOutput($0); audio.saveSettings() }), devices: audio.outputs)
                    }
                }

                HStack(spacing: 8) {
                    Picker(L("Kanał z radia"), selection: $audio.inputChannel) {
                        ForEach(AudioManager.InputChannel.allCases) { Text($0.name).tag($0) }
                    }
                    .fixedSize()
                    .help(L("Radia z dwoma odbiornikami (IC-9700) dają przez USB dźwięk stereo: lewy kanał - MAIN, prawy - SUB. Auto: SUB podczas śledzenia satelity w trybie satelitarnym (odbiór na SUB), poza tym MAIN."))
                    if audio.inputChannel == .auto, audio.satelliteSUB {
                        Text(L("teraz SUB - satelita")).font(.caption).foregroundStyle(.secondary)
                    }
                }

                HStack(spacing: 12) {
                    Button(audio.listening ? L("Zatrzymaj odsłuch") : L("Włącz odsłuch")) {
                        audio.toggleListening()
                    }
                    .frame(width: 150)
                    Slider(value: $audio.rxVolume, in: 0...1).frame(width: 140)
                    AudioLevelBar(levels: audio.levels, transmit: false).frame(width: 100)
                    Spacer()
                    Button(L("Odśwież urządzenia")) { audio.refreshDevices() }
                        .disabled(audio.listening)
                }

                HStack(spacing: 12) {
                    Toggle(L("Nadawaj audio z Maca przez USB"), isOn: $audio.txOverUSB)
                        .frame(width: 270, alignment: .leading)
                    Slider(value: $audio.txVolume, in: 0...1).frame(width: 140)
                    AudioLevelBar(levels: audio.levels, transmit: true).frame(width: 100)
                }

                // Redukcja szumu: między wyjściem audio radia a słuchawkami (DSP na Macu)
                HStack(spacing: 12) {
                    Text(L("Redukcja szumu")).font(.callout.bold())
                    Picker("", selection: $audio.nrLevel) {
                        ForEach(AudioDenoiser.Level.allCases, id: \.self) { Text($0.name).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 460)
                    Toggle(L("Pasmo głosu 250–2900 Hz"), isOn: $audio.nrVoiceBand)
                    Toggle(L("Wyrównanie głośności"), isOn: $audio.nrAGC)
                        .disabled(audio.nrLevel == .off)
                    Toggle(L("ANF – gwizdy"), isOn: $audio.nrANF)
                        .help(L("Automatycznie wycina gwizdy i nośne (np. stacja strojąca obok)"))
                    Toggle(L("NB – trzaski"), isOn: $audio.nrNB)
                        .help(L("Wygasza trzaski i impulsy (wyładowania atmosferyczne, zakłócenia iskrowe)"))
                }
                .help(L("Filtr działa tylko na odsłuch na Macu (słuchawki/głośniki); widmo i dekodery dostają dźwięk bez zmian. Opóźnienie ok. 21 ms."))

                if audio.nrLevel == .ai {
                    HStack(spacing: 10) {
                        Text(L("Siła AI: {1}%", Int((audio.aiStrength * 100).rounded()))).font(.caption.monospacedDigit())
                        Slider(value: $audio.aiStrength, in: 0.3...1).frame(width: 160)
                        Text(L("AI najlepiej działa przy stacjach dobrze słyszalnych w hałasie. Słabe stacje DX (na poziomie szumu) wycina - dla nich wybierz poziom Głos DX."))
                            .font(.caption)
                            .foregroundStyle(Theme.warn)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                // korektory odsłuchu (RX) i nadawania (TX) obok siebie
                // obok siebie, a gdy okno za wąskie - jeden pod drugim (zamiast ściskać suwaki i napisy)
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 20) {
                        EqualizerView(audio: audio)
                        Divider().frame(height: 160)
                        TXEqualizerView(audio: audio)
                    }
                    VStack(alignment: .leading, spacing: 14) {
                        EqualizerView(audio: audio)
                        Divider()
                        TXEqualizerView(audio: audio)
                    }
                }

                // APF - wąski filtr szczytowy dla CW (to samo ustawienie co w zakładce CW)
                HStack(spacing: 12) {
                    Toggle(L("APF (CW)"), isOn: $audio.apfEnabled)
                        .font(.callout.bold())
                    Picker("", selection: $audio.apfBandwidth) {
                        Text("50 Hz").tag(50.0)
                        Text("100 Hz").tag(100.0)
                        Text("200 Hz").tag(200.0)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 210)
                    .disabled(!audio.apfEnabled)
                    Text(L("Środek filtra podąża za tonem dekodera CW (albo stacją wskazaną w widmie zakładki CW)."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Text(L("Ustawienia zapisują się same, osobno dla każdego radia. Wspólne są głośniki / słuchawki, mikrofon i filtr odsłuchu."))
                    .font(.caption).foregroundStyle(.secondary)

                HStack(spacing: 12) {
                    Button(L("Zapisz ustawienia")) { audio.saveSettings() }
                        .help(L("Zapisuje urządzenia, głośności, nadawanie przez USB i stan odsłuchu - program będzie startował z tymi ustawieniami do następnego zapisu"))
                    if audio.saved == nil {
                        Text(L("Ustawienia nie są zapisane - po ponownym uruchomieniu program dobierze urządzenia sam."))
                            .font(.caption).foregroundStyle(Theme.warn)
                    } else if audio.hasUnsavedChanges {
                        Text(L("Zmiany niezapisane")).font(.caption).foregroundStyle(Theme.warn)
                    } else {
                        Text(audio.listening ? L("Zapisane - program startuje z tymi ustawieniami i włączonym odsłuchem.")
                                             : L("Zapisane - program startuje z tymi ustawieniami."))
                            .font(.caption).foregroundStyle(Theme.ok)
                    }
                }

                if let message = audio.message.map(Lr) {
                    Text(message).font(.caption).foregroundStyle(Theme.warn)
                }
            }
            .padding(6)
        }
    }

    private func devicePicker(_ title: String,
                              selection: Binding<AudioDeviceID>,
                              devices: [AudioDevice]) -> some View {
        Picker(title, selection: selection) {
            Text(L("— brak —")).tag(AudioDeviceID(0))
            ForEach(devices) { device in Text(audio.label(for: device, in: devices)).tag(device.id) }
        }
    }
}

/// Pasek stanu: głośność odsłuchu (ta sama co w zakładce AUDIO) i wyciszenie. Bez wskaźnika poziomu - element
/// odświeżany kilkanaście razy na sekundę obciążałby okno.
struct StatusAudioControl: View {
    @ObservedObject var audio: AudioManager

    var body: some View {
        HStack(spacing: 4) {
            Button { audio.rxMuted.toggle() } label: {
                Image(systemName: audio.rxMuted ? "speaker.slash.fill" : volumeSymbol)
                    .foregroundStyle(audio.rxMuted ? Theme.tx : (audio.listening ? Theme.text : .secondary))
                    .frame(width: 18)
            }
            .buttonStyle(.borderless)
            .help(audio.rxMuted ? L("Włącz dźwięk odsłuchu") : L("Wycisz odsłuch"))
            Slider(value: Binding(get: { audio.rxVolume }, set: { audio.rxVolume = $0; if audio.rxMuted { audio.rxMuted = false } }),
                   in: 0...1)
                .controlSize(.mini)
                .frame(width: 100)
                .help(audio.listening ? L("Głośność odsłuchu") : L("Głośność odsłuchu (odsłuch wyłączony - włącz w zakładce AUDIO)"))
            Text(audio.rxMuted ? L("wycisz.") : "\(Int((audio.rxVolume * 100).rounded()))%")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 40, alignment: .leading)
        }
    }

    private var volumeSymbol: String {
        audio.rxVolume < 0.01 ? "speaker.fill" : audio.rxVolume < 0.4 ? "speaker.wave.1.fill" : "speaker.wave.2.fill"
    }
}


