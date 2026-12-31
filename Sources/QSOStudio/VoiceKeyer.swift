import Foundation
import AVFoundation
import AudioGuard
import CoreAudio

// MARK: - Klucznik głosowy (DVK)

/// Komunikaty głosowe nagrane mikrofonem Maca (urządzenie „Mikrofon (TX)” z zakładki AUDIO) i nadawane do radia
/// (urządzenie „Do radia (TX)”) z PTT przez CAT. Sześć pamięci, powtarzanie CQ co N sekund, podsłuch w Macu.
/// Pliki: ~/Library/Application Support/QSO Studio/DVK/dvk1.caf … dvk6.caf.
@MainActor
final class VoiceKeyer: ObservableObject {
    static let shared = VoiceKeyer()
    static let slotCount = 6
    static let maxSeconds: TimeInterval = 60

    struct Slot: Identifiable {
        let id: Int
        var label: String
        var duration: TimeInterval?
    }

    @Published private(set) var slots: [Slot] = []
    @Published private(set) var recordingSlot: Int?
    @Published private(set) var playingSlot: Int?
    @Published private(set) var transmitting = false
    @Published private(set) var inputLevel: Float = 0
    @Published private(set) var status = "" { didSet { if !status.isEmpty, status != oldValue { AppLog.info("Klucznik", status) } } }
    /// Powtarzanie (CQ): po zakończeniu komunikatu przerwa i ponownie - do Stop albo PTT z klawiatury.
    @Published private(set) var repeating = false
    @Published var repeatInterval: Double { didSet { d.set(repeatInterval, forKey: "dvk.repeat") } }
    /// Poziom nadawania (tłumienie dB, jak „Poziom TX” w FT8).
    @Published var txAttenuationDB: Double {
        didSet { d.set(txAttenuationDB, forKey: "dvk.txdB"); player?.volume = Float(gain) }
    }
    @Published var monitor: Bool { didSet { d.set(monitor, forKey: "dvk.monitor") } }

    var gain: Double { pow(10, min(0, max(-30, txAttenuationDB)) / 20) }

    private let d = UserDefaults.standard
    private weak var audio: AudioManager?
    private weak var cat: CATClient?
    private var recorder: AVAudioEngine?
    private var recordFile: AVAudioFile?
    private var recordStarted = Date()
    private var engine: AVAudioEngine?
    private var player: AVAudioPlayerNode?
    private var monitorEngine: AVAudioEngine?
    private var repeatTask: Task<Void, Never>?
    private var stopTimer: Timer?

    static let folder: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let url = base.appendingPathComponent("QSO Studio/DVK", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }()

    static func url(_ slot: Int) -> URL { folder.appendingPathComponent("dvk\(slot).caf") }

    private init() {
        repeatInterval = d.object(forKey: "dvk.repeat") as? Double ?? 4
        txAttenuationDB = d.object(forKey: "dvk.txdB") as? Double ?? -6
        monitor = d.object(forKey: "dvk.monitor") as? Bool ?? true
        let defaults = ["CQ", L("Raport"), "TU / QRZ", L("Znak"), "73", L("Wolna")]
        slots = (1...Self.slotCount).map { i in
            Slot(id: i, label: d.string(forKey: "dvk.label\(i)") ?? defaults[i - 1], duration: Self.duration(of: i))
        }
    }

    func attach(audio: AudioManager, cat: CATClient) {
        self.audio = audio
        self.cat = cat
    }

    static func duration(of slot: Int) -> TimeInterval? {
        guard let file = try? AVAudioFile(forReading: url(slot)), file.length > 0 else { return nil }
        return Double(file.length) / file.processingFormat.sampleRate
    }

    func rename(_ slot: Int, _ label: String) {
        guard let index = slots.firstIndex(where: { $0.id == slot }) else { return }
        slots[index].label = label
        d.set(label, forKey: "dvk.label\(slot)")
    }

    // MARK: Nagrywanie

    func toggleRecording(_ slot: Int) {
        if recordingSlot == slot { stopRecording(); return }
        guard recordingSlot == nil, !transmitting else { return }
        AVCaptureDevice.requestAccess(for: .audio) { [weak self] granted in
            Task { @MainActor [weak self] in
                guard let self else { return }
                guard granted else {
                    self.status = L("Brak zgody na mikrofon - Ustawienia systemowe → Prywatność → Mikrofon → QSO Studio.")
                    return
                }
                self.startRecording(slot)
            }
        }
    }

    private func startRecording(_ slot: Int) {
        let engine = AVAudioEngine()
        if let mic = audio?.micIn, mic != 0 {
            try? engine.inputNode.auAudioUnit.setDeviceID(mic)
        }
        let input = engine.inputNode
        // format urządzenia; wyjście węzła bywa jeszcze w formacie domyślnego wejścia Maca (np. AirPods)
        let hardware = input.inputFormat(forBus: 0)
        let format = hardware.sampleRate > 0 && hardware.channelCount > 0 ? hardware : input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else {
            status = L("Mikrofon niedostępny - wybierz „Mikrofon (TX)” w zakładce AUDIO.")
            return
        }
        // zapis mono (pierwszy kanał) w formacie wejścia
        guard let mono = AVAudioFormat(standardFormatWithSampleRate: format.sampleRate, channels: 1),
              let file = try? AVAudioFile(forWriting: Self.url(slot), settings: mono.settings) else {
            status = L("Nie mogę zapisać pliku komunikatu")
            return
        }
        let refused = QSOAudioInstallTap(input, 2048, format) { [weak self] buffer, _ in
            guard let channel = buffer.floatChannelData?[0],
                  let out = AVAudioPCMBuffer(pcmFormat: mono, frameCapacity: buffer.frameLength) else { return }
            out.frameLength = buffer.frameLength
            out.floatChannelData![0].update(from: channel, count: Int(buffer.frameLength))
            try? file.write(from: out)
            var peak: Float = 0
            for i in 0..<Int(buffer.frameLength) { peak = max(peak, abs(channel[i])) }
            Task { @MainActor [weak self] in self?.inputLevel = peak }
        }
        if let refused {                                       // np. mikrofon właśnie podłączony
            status = L("Mikrofon: {1}", refused.localizedDescription)
            return
        }
        do {
            engine.prepare()
            try engine.start()
        } catch {
            input.removeTap(onBus: 0)
            status = L("Mikrofon: {1}", error.localizedDescription)
            return
        }
        recorder = engine
        recordFile = file
        recordingSlot = slot
        recordStarted = Date()
        status = L("Nagrywanie „{1}”… (kliknij ponownie, aby zakończyć; najwyżej {2} s)",
                   slots.first { $0.id == slot }?.label ?? "", Int(Self.maxSeconds))
        stopTimer?.invalidate()
        stopTimer = Timer.scheduledTimer(withTimeInterval: Self.maxSeconds, repeats: false) { [weak self] _ in
            Task { @MainActor [weak self] in self?.stopRecording() }
        }
    }

    func stopRecording() {
        guard let slot = recordingSlot else { return }
        stopTimer?.invalidate()
        recorder?.inputNode.removeTap(onBus: 0)
        recorder?.stop()
        recorder = nil
        recordFile = nil
        recordingSlot = nil
        inputLevel = 0
        if let index = slots.firstIndex(where: { $0.id == slot }) { slots[index].duration = Self.duration(of: slot) }
        status = L("Nagrano {1} s", String(format: "%.1f", Date().timeIntervalSince(recordStarted)))
    }

    func delete(_ slot: Int) {
        try? FileManager.default.removeItem(at: Self.url(slot))
        if let index = slots.firstIndex(where: { $0.id == slot }) { slots[index].duration = nil }
    }

    // MARK: Nadawanie

    /// Nadaje komunikat: PTT przez CAT, dźwięk do „Do radia (TX)”; `repeat` - powtarzanie (CQ).
    func transmit(_ slot: Int, armed: Bool, repeat shouldRepeat: Bool = false) {
        if playingSlot != nil { stop(); return }
        guard armed else { status = L("Nadawanie zablokowane - włącz zgodę TX na pasku radia."); return }
        guard let audio, let cat else { return }
        guard cat.isConnected else { status = TXLock.requirement; return }
        guard audio.radioOut != 0 else { status = L("Wybierz w zakładce AUDIO urządzenie „Do radia (TX)”."); return }
        guard let duration = Self.duration(of: slot) else { status = L("Pamięć {1} jest pusta - najpierw nagraj komunikat.", slot); return }
        guard duration + 1 <= cat.txTimeout else {
            status = L("Komunikat trwa {1} s, a limit nadawania to {2} s.", Int(duration.rounded()), Int(cat.txTimeout))
            return
        }
        repeating = shouldRepeat
        play(slot, audio: audio, cat: cat)
    }

    private func play(_ slot: Int, audio: AudioManager, cat: CATClient) {
        guard let file = try? AVAudioFile(forReading: Self.url(slot)) else { return }
        let engine = AVAudioEngine()
        let player = AVAudioPlayerNode()
        do {
            try engine.outputNode.auAudioUnit.setDeviceID(audio.radioOut)
            engine.attach(player)
            engine.connect(player, to: engine.mainMixerNode, format: file.processingFormat)
            player.volume = Float(gain)
            engine.prepare()
            try engine.start()
        } catch {
            status = L("Audio TX: {1}", error.localizedDescription)
            return
        }
        self.engine = engine
        self.player = player
        playingSlot = slot
        transmitting = true
        if monitor { startMonitor(slot, device: audio.speakerOut) }
        cat.ptt(true)
        status = L("Nadaję „{1}”", slots.first { $0.id == slot }?.label ?? "")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
            guard let self, self.playingSlot == slot, let player = self.player else { return }
            player.scheduleFile(file, at: nil, completionCallbackType: .dataPlayedBack) { [weak self] _ in
                Task { @MainActor [weak self] in
                    try? await Task.sleep(nanoseconds: 120_000_000)
                    self?.finished(slot)
                }
            }
            if let error = QSOAudioPlay(player, nil) {
                self.stop()                                        // zwalnia PTT
                self.status = L("Audio TX: {1}", error.localizedDescription)
            }
        }
    }

    /// Podsłuch nadawanego komunikatu w głośnikach Maca (radio zwykle nie oddaje dźwięku TX przez USB).
    private func startMonitor(_ slot: Int, device: AudioDeviceID) {
        guard let file = try? AVAudioFile(forReading: Self.url(slot)) else { return }
        let engine = AVAudioEngine()
        let player = AVAudioPlayerNode()
        if device != 0 { try? engine.outputNode.auAudioUnit.setDeviceID(device) }
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: file.processingFormat)
        player.volume = 0.5
        do { engine.prepare(); try engine.start() } catch { return }
        monitorEngine = engine
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            player.scheduleFile(file, at: nil)
            _ = QSOAudioPlay(player, nil)
        }
    }

    private func finished(_ slot: Int) {
        guard playingSlot == slot else { return }
        releaseTX()
        guard repeating, let audio, let cat else { status = ""; return }
        status = L("Powtórzenie za {1} s - Stop albo Esc kończy", Int(repeatInterval))
        repeatTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(max(1, self?.repeatInterval ?? 4) * 1_000_000_000))
            guard let self, !Task.isCancelled, self.repeating, cat.txArmed, cat.isConnected else {
                self?.repeating = false
                return
            }
            self.play(slot, audio: audio, cat: cat)
        }
    }

    private func releaseTX() {
        player?.stop()
        engine?.stop()
        monitorEngine?.stop()
        player = nil
        engine = nil
        monitorEngine = nil
        if transmitting { cat?.ptt(false) }
        transmitting = false
        playingSlot = nil
    }

    /// Stop: koniec komunikatu i powtarzania, PTT puszczone.
    func stop() {
        repeatTask?.cancel()
        repeatTask = nil
        repeating = false
        releaseTX()
        status = L("Zatrzymano")
    }

    /// Odsłuch nagrania w Macu (bez nadawania).
    func preview(_ slot: Int) {
        guard playingSlot == nil else { return }
        startMonitor(slot, device: audio?.speakerOut ?? 0)
    }
}
