import Foundation
import AVFoundation
import AudioGuard
import CoreAudio

/// Dźwięk z programu do radia (SSTV, RTTY, PSK): poziom działa na żywo, a gdy system zatrzyma silnik audio, dźwięk
/// jest wznawiany; jeśli się nie da - `onLost` i moduł zwalnia PTT (zamiast nadawać samą nośną).
@MainActor
final class TXAudioPlayer {
    /// Koniec sygnału; liczba przerw po drodze.
    var onFinished: ((Int) -> Void)?
    /// Dźwięku nie udało się wznowić.
    var onLost: (() -> Void)?

    private let module: String
    private var engine: AVAudioEngine?
    private var player: AVAudioPlayerNode?
    private var observer: NSObjectProtocol?
    private var samples: [Float] = []
    private var rate = 48_000.0
    private var device: AudioDeviceID = 0
    private var monitor: TXAudioMonitor?
    private var recovering = false
    /// Rośnie przy każdym uruchomieniu i zatrzymaniu - spóźnione zgłoszenia starego odtwarzacza są pomijane.
    private var generation = 0

    init(module: String) { self.module = module }

    /// Poziom 0…1 - głośność odtwarzacza, więc suwak działa także w trakcie nadawania (jak w FT8).
    var level: Double = 1 { didSet { player?.volume = Self.volume(level) } }

    private static func volume(_ level: Double) -> Float { Float(max(0, min(1, level))) }

    /// Uruchomienie silnika - przed PTT, żeby błąd urządzenia nie włączał nadawania.
    func prepare(samples: [Float], rate: Double, device: AudioDeviceID) throws {
        stop()
        self.samples = samples
        self.rate = rate
        self.device = device
        try open()
    }

    /// Start sygnału (po przełączeniu radia na nadawanie).
    func play() {
        monitor = TXAudioMonitor(duration: Double(samples.count) / rate, now: Self.now)
        // silnik mógł stanąć między uruchomieniem a PTT
        if engine?.isRunning == true { schedule(from: 0) } else { recover() }
    }

    /// Kontrola co ok. 0,5 s z zegara modułu.
    func check() {
        guard !recovering, var monitor else { return }
        var position: Int64?
        if let player, let node = player.lastRenderTime, node.isSampleTimeValid,
           let time = player.playerTime(forNodeTime: node), time.isSampleTimeValid {
            position = time.sampleTime
        }
        let verdict = monitor.check(now: Self.now, engineRunning: engine?.isRunning ?? false, position: position)
        self.monitor = monitor
        react(verdict)
    }

    func stop() {
        monitor = nil
        recovering = false
        samples = []
        close()
    }

    // MARK: - Wewnętrzne

    private static var now: Double { ProcessInfo.processInfo.systemUptime }

    private func react(_ verdict: TXAudioMonitor.Verdict) {
        switch verdict {
        case .ok: break
        case .interrupted: recover()
        case .finished:
            let interruptions = monitor?.restarts ?? 0
            stop()
            onFinished?(interruptions)
        }
    }

    private func open() throws {
        let engine = AVAudioEngine()
        let player = AVAudioPlayerNode()
        guard let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1) else {
            throw CocoaError(.featureUnsupported)
        }
        try engine.outputNode.auAudioUnit.setDeviceID(device)
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
        engine.prepare()
        try engine.start()
        player.volume = Self.volume(level)
        self.engine = engine
        self.player = player
        // Samo wskazanie urządzenia też wysyła to powiadomienie - liczy się tylko silnik, który naprawdę stanął.
        observer = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: engine, queue: nil) { [weak self] _ in
                Task { @MainActor in self?.check() }
            }
    }

    private func close() {
        generation += 1
        if let observer { NotificationCenter.default.removeObserver(observer) }
        observer = nil
        player?.stop()
        engine?.stop()
        player = nil
        engine = nil
    }

    private func schedule(from seconds: Double) {
        let first = min(max(0, Int(seconds * rate)), samples.count)
        let count = samples.count - first
        guard count > 0, let player,
              let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(count)),
              let data = buffer.floatChannelData?[0] else {
            react(.finished)
            return
        }
        buffer.frameLength = AVAudioFrameCount(count)
        samples.withUnsafeBufferPointer { source in
            if let base = source.baseAddress { data.update(from: base + first, count: count) }
        }
        let current = generation
        // koniec zgłaszany po faktycznym odtworzeniu - PTT nie utnie końcówki
        player.scheduleBuffer(buffer, completionCallbackType: .dataPlayedBack) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.generation == current, let monitor = self.monitor else { return }
                self.react(monitor.completed(now: Self.now))
            }
        }
        if let error = QSOAudioPlay(player, nil) {              // silnik stanął tuż przed startem - nowy silnik
            AppLog.warn(module, "odtwarzanie do radia: \(error.localizedDescription)")
            recover()
        }
    }

    /// Silnik stanął: nowy silnik na tym samym urządzeniu i dalszy ciąg sygnału.
    private func recover() {
        guard !recovering, monitor != nil else { return }
        recovering = true
        close()
        let current = generation
        AppLog.warn(module, "dźwięk do radia przerwany w trakcie nadawania - wznawiam")
        Task { @MainActor [weak self] in
            while true {
                try? await Task.sleep(nanoseconds: 300_000_000)      // system kończy zmianę urządzeń
                guard let self, self.generation == current, self.recovering, var monitor = self.monitor else { return }
                let next = monitor.restart(now: Self.now)
                self.monitor = monitor
                guard let offset = next else {
                    let done = monitor.completed(now: Self.now) == .finished
                    self.recovering = false
                    if done { self.react(.finished) } else {
                        AppLog.error(self.module, "dźwięku do radia nie udało się wznowić")
                        self.stop()
                        self.onLost?()
                    }
                    return
                }
                do {
                    try self.open()
                    self.recovering = false
                    AppLog.info(self.module, String(format: "dźwięk do radia wznowiony od %.1f s", offset))
                    self.schedule(from: offset)
                    return
                } catch {
                    AppLog.warn(self.module, "wznowienie dźwięku: \(error.localizedDescription)")
                }
            }
        }
    }
}
