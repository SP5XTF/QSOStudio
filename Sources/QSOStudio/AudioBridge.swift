import Foundation
import AVFoundation
import CoreAudio

enum AudioError: LocalizedError {
    case noDevice
    case badFormat
    /// Urządzenie jest na liście, ale system zgłasza, że nie działa (odłączane, jeszcze niegotowe).
    case deviceNotReady
    /// macOS nie zakończył uruchamiania w limicie czasu.
    case notResponding
    /// W trakcie uruchamiania przyszło zatrzymanie albo nowsze uruchomienie - nie jest to błąd dla użytkownika.
    case superseded

    var errorDescription: String? {
        switch self {
        case .noDevice:
            return L("Nie wybrano urządzenia audio")
        case .badFormat:
            return L("Urządzenie wejściowe zgłasza nieprawidłowy format (sprawdź próbkowanie 48 kHz w aplikacji Konfiguracja Audio MIDI)")
        case .deviceNotReady:
            return L("Urządzenie audio nie jest gotowe - sprawdź kabel USB i zasilanie")
        case .notResponding:
            return L("System dźwięku macOS nie odpowiada")
        case .superseded:
            return nil
        }
    }
}

/// Przenosi dźwięk z jednego urządzenia (wejście) na inne (wyjście).
/// AVAudioEngine na macOS używa jednego urządzenia na silnik, więc używamy dwóch:
/// jeden nagrywa (tap na inputNode), drugi odtwarza (AVAudioPlayerNode).
/// Silniki uruchamiają się i zatrzymują w `AudioLane`, nigdy na wątku głównym - system potrafi przy tym nie wrócić.
final class AudioBridge: @unchecked Sendable {
    /// Jedno uruchomienie toru: własne silniki i odtwarzacz. Silniki dotyka tylko kolejka `lane`.
    private final class Path: @unchecked Sendable {
        var capture: AVAudioEngine? = AVAudioEngine()
        var play: AVAudioEngine? = AVAudioEngine()
        let player = AVAudioPlayerNode()
        var input: AVAudioInputNode?                          // z założonym odczytem próbek
        var observers: [NSObjectProtocol] = []
        let startedAt = CFAbsoluteTimeGetCurrent()
        /// Bufory w kolejce odtwarzacza (pod blokadą AudioBridge).
        var pending = 0

        func tearDown() {
            for observer in observers { NotificationCenter.default.removeObserver(observer) }
            observers.removeAll()
            input?.removeTap(onBus: 0)
            input = nil
            capture?.stop()
            player.stop()
            play?.stop()
        }

        func releaseEngines() {
            capture = nil
            play = nil
        }
    }

    /// Najdłuższe uruchamianie silników. Zwykle ułamek sekundy, przy znikających urządzeniach bywało ok. 19 s.
    private let startTimeout: Double
    private let lane: AudioLane
    private let lock = NSLock()
    private var path: Path?
    /// Numer ostatniego uruchomienia albo zatrzymania - starsze uruchomienie, które skończy się później, jest odrzucane.
    private var generation = 0

    init(label: String, startTimeout: Double = 30) {
        lane = AudioLane(label: label)
        self.startTimeout = startTimeout
    }

    var running: Bool {
        lock.lock(); defer { lock.unlock() }
        return path != nil
    }

    /// Ile uruchomień macOS nigdy nie zakończył.
    var stuckStarts: Int { lane.stuckCount }

    /// Czas ostatniej próbki z wejścia - strażnik w AudioManager wykrywa zatrzymany tor (np. po uśpieniu monitora).
    private var lastInputTime: CFAbsoluteTime = 0
    /// Zmiana konfiguracji silnika audio (zniknęło urządzenie, np. głośniki monitora po uśpieniu) - silnik
    /// zatrzymuje się i wymaga ponownego uruchomienia; wywoływane poza głównym wątkiem.
    var onConfigurationChange: (@Sendable () -> Void)?

    /// Sekundy od ostatniej próbki z wejścia (nieskończoność - tor nie działa).
    var secondsSinceInput: Double {
        lock.lock(); defer { lock.unlock() }
        guard path != nil, lastInputTime > 0 else { return .infinity }
        return CFAbsoluteTimeGetCurrent() - lastInputTime
    }
    /// Gdy true, dźwięk nie jest przekazywany dalej (miernik poziomu nadal działa).
    /// Wyciszenie odsłuchu (nadawanie z mikrofonu Maca). Po zdjęciu - rozbieg filtrów i płynne narastanie.
    var muted = false { didSet { if oldValue && !muted { startRecovery() } } }
    /// Radio nadaje (stan z CAT, każde źródło modulacji - też mikrofon radia, FT8, RTTY…): odsłuch i filtry
    /// zamrożone. Wcześniej działały podczas nadawania: wyrównanie głośności podkręcało wzmocnienie na ciszy,
    /// a redukcja szumu dopasowywała się do niej - po nadawaniu było głośniej, dopóki filtry nie wróciły.
    var radioTransmitting = false { didSet { if oldValue && !radioTransmitting { startRecovery() } } }
    /// Po nadawaniu: do tej chwili dźwięk przechodzi przez filtry (dopasowanie), ale nie trafia do słuchawek
    /// (radio przełącza się na odbiór, jego AGC dochodzi do siebie - stan przejściowy).
    private var primeUntil: CFAbsoluteTime = 0
    /// Płynne narastanie głośności po rozbiegu (0 → 1).
    private var fadeLevel: Float = 1
    /// Czas rozbiegu i narastania po nadawaniu: SSB/cyfrowe 0,35 + 0,25 s; CW krótko (0,12 + 0,08 s) -
    /// przy break-in operator chce słyszeć pasmo zaraz po ostatnim znaku.
    var recoveryHold: Double = 0.35
    var recoveryFade: Double = 0.25

    private func startRecovery() {
        lock.lock()
        primeUntil = CFAbsoluteTimeGetCurrent() + recoveryHold
        fadeLevel = 0
        lock.unlock()
    }
    /// Kanał wejścia: 0 - lewy, 1 - prawy, -1 - oba zmiksowane. Radio z dwoma odbiornikami (IC-9700 przez USB)
    /// daje dźwięk stereo: lewy kanał - MAIN, prawy - SUB. Wcześniej brany był zawsze kanał 0 (MAIN).
    var inputChannel: Int {
        get { lock.lock(); defer { lock.unlock() }; return channelSelection }
        set { lock.lock(); channelSelection = newValue; lock.unlock() }
    }
    private var channelSelection = 0
    var onLevel: (@Sendable (Float) -> Void)?
    /// Próbki kanału 0 i częstotliwość próbkowania (wątek audio - tylko kopiuj i kolejkuj).
    var onSamples: (@Sendable ([Float], Double) -> Void)?
    /// Redukcja szumu odsłuchu (tylko ścieżka do słuchawek - widmo, SSTV i miernik dostają sygnał bez filtra).
    let denoiser = AudioDenoiser()
    /// Tor nadawania (mikrofon → radio): korektor nadawania (ustawienia wspólne, filtry - na wątku audio).
    var appliesTXEqualizer = false
    private var txEqualizer = TXEqualizer()
    var volume: Float {
        get { lock.lock(); defer { lock.unlock() }; return volumeLevel }
        set {
            lock.lock()
            volumeLevel = newValue
            let active = path
            lock.unlock()
            if let active { lane.post { active.play?.mainMixerNode.outputVolume = newValue } }
        }
    }
    private var volumeLevel: Float = 0.8

    /// Uruchamia tor od nowa. Wraca, gdy dźwięk ruszył; rzuca `superseded`, gdy w międzyczasie przyszło `stop()` albo
    /// kolejne `start()`. Numer uruchomienia jest nadawany od razu na wątku głównym, więc liczy się ostatnie wywołanie.
    @MainActor
    func start(inputID: AudioDeviceID, outputID: AudioDeviceID) async throws {
        let token = detach()
        guard inputID != 0, outputID != 0 else { throw AudioError.noDevice }
        do {
            try await lane.run(timeout: startTimeout) { [self] in
                try open(token, inputID: inputID, outputID: outputID)
            }
        } catch is AudioLane.TimedOut {
            guard isCurrent(token) else { throw AudioError.superseded }
            _ = detach()                                      // gdyby spóźniony start jednak się skończył - odrzuć go
            throw AudioError.notResponding
        }
    }

    func stop() { _ = detach() }

    /// Odłącza działający tor: wątek audio przestaje przekazywać próbki od razu, silniki zatrzymują się w kolejce.
    private func detach() -> Int {
        lock.lock()
        generation += 1
        let token = generation, old = path
        path = nil
        lock.unlock()
        if let old { discard(old) }
        return token
    }

    private func isCurrent(_ token: Int) -> Bool {
        lock.lock(); defer { lock.unlock() }
        return generation == token
    }

    private func discard(_ old: Path) {
        lane.post { old.tearDown() }
        lane.post(after: 1) { old.releaseEngines() }          // wątek audio mógł jeszcze oddawać ostatni bufor
    }

    /// W kolejce `lane`.
    private func open(_ token: Int, inputID: AudioDeviceID, outputID: AudioDeviceID) throws {
        guard isCurrent(token) else { throw AudioError.superseded }
        guard AudioDevices.isAlive(inputID), AudioDevices.isAlive(outputID) else { throw AudioError.deviceNotReady }
        let new = Path()
        guard let capture = new.capture, let play = new.play else { return }
        for engine in [capture, play] {
            new.observers.append(NotificationCenter.default.addObserver(
                forName: .AVAudioEngineConfigurationChange, object: engine, queue: nil) { [weak self, weak new] _ in
                    // powiadomienie przychodzi na wątku systemu audio - nie może na nic czekać
                    self?.lane.post { [weak self, weak new] in
                        guard let self, let new else { return }
                        self.configurationChanged(new)
                    }
                })
        }
        do {
            let input = capture.inputNode
            try input.auAudioUnit.setDeviceID(inputID)
            let format = input.outputFormat(forBus: 0)
            guard format.sampleRate > 0, format.channelCount > 0 else { throw AudioError.badFormat }

            try play.outputNode.auAudioUnit.setDeviceID(outputID)
            play.attach(new.player)
            play.connect(new.player, to: play.mainMixerNode, format: format)
            play.mainMixerNode.outputVolume = volume
            play.prepare()
            try play.start()
            new.player.play()

            input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self, weak new] buffer, _ in
                guard let self, let new else { return }
                self.forward(buffer, new)
            }
            new.input = input
            capture.prepare()
            try capture.start()
        } catch {
            discard(new)
            throw error
        }
        lock.lock()
        let wanted = generation == token
        if wanted {
            path = new
            lastInputTime = CFAbsoluteTimeGetCurrent()        // start - strażnik daje czas na pierwsze próbki
        }
        lock.unlock()
        guard wanted else {
            discard(new)
            throw AudioError.superseded
        }
    }

    /// W kolejce `lane`. Sam start silnika (wskazanie urządzeń) wywołuje to powiadomienie - reakcja na nie dawała pętlę
    /// ponownych uruchomień co ok. 1 s (szarpanie skopu, opóźnienie 200 ms). Tylko gdy silnik naprawdę stanął
    /// i nie tuż po starcie.
    private func configurationChanged(_ changed: Path) {
        lock.lock()
        let active = path === changed
        lock.unlock()
        guard active, CFAbsoluteTimeGetCurrent() - changed.startedAt > 3 else { return }
        guard changed.capture?.isRunning != true || changed.play?.isRunning != true else { return }
        onConfigurationChange?()
    }

    // MARK: - Wątek audio

    private func forward(_ input: AVAudioPCMBuffer, _ source: Path) {
        lock.lock()
        let active = path === source                           // tor zatrzymany albo jeszcze nieuruchomiony do końca
        if active { lastInputTime = CFAbsoluteTimeGetCurrent() }
        lock.unlock()
        guard active else { return }
        // wybrany kanał (albo oba) na kanał 0 - z niego liczą się poziom, widmo, dekodery i odsłuch
        var buffer = input
        var remapped = false
        let selected = inputChannel
        let channels = Int(input.format.channelCount)
        if selected != 0, channels > 1, let copy = Self.copy(of: input), let d = copy.floatChannelData {
            let n = Int(copy.frameLength)
            if selected < 0 {
                for i in 0..<n { d[0][i] = 0.5 * (d[0][i] + d[1][i]) }
            } else {
                d[0].update(from: d[min(selected, channels - 1)], count: n)
            }
            buffer = copy
            remapped = true
        }
        let frames = Int(buffer.frameLength)
        if let channel = buffer.floatChannelData?[0], frames > 0 {
            var sum: Float = 0
            for i in 0..<frames { sum += channel[i] * channel[i] }
            onLevel?((sum / Float(frames)).squareRoot())
        }

        // Widmo liczymy także podczas wyciszenia (np. w trakcie nadawania).
        if let onSamples, let channel = buffer.floatChannelData?[0], frames > 0 {
            onSamples(Array(UnsafeBufferPointer(start: channel, count: frames)), buffer.format.sampleRate)
        }

        if muted || radioTransmitting { return }                // nadawanie: filtry zamrożone, bez odsłuchu

        lock.lock()
        let queued = source.pending, stillActive = path === source
        let priming = CFAbsoluteTimeGetCurrent() < primeUntil
        lock.unlock()
        guard stillActive else { return }
        if queued > 8 { return }   // różnica zegarów urządzeń: gubimy nadmiar zamiast narastać opóźnienie

        guard let copy = Self.copy(of: buffer) else { return }
        if let data = copy.floatChannelData, copy.frameLength > 0 {
            let count = Int(copy.frameLength)
            var processed = denoiser.process(data[0], count: count, sampleRate: copy.format.sampleRate)
            if appliesTXEqualizer, let gains = TXEqualizerConfig.shared.activeGains {
                txEqualizer.process(data[0], count: count, gains: gains, sampleRate: copy.format.sampleRate)
                processed = true
            }
            if priming { return }                                    // rozbieg po nadawaniu: filtry tak, słuchawki nie
            lock.lock(); var fade = fadeLevel; lock.unlock()
            if fade < 1 {
                // płynne narastanie po nadawaniu (bez skoku głośności i trzasku)
                let step = Float(1 / (max(recoveryFade, 0.01) * max(copy.format.sampleRate, 1)))
                for i in 0..<count {
                    data[0][i] *= fade
                    fade = min(1, fade + step)
                }
                processed = true
                lock.lock(); fadeLevel = fade; lock.unlock()
            }
            if processed || remapped {
                // mono - wynik kanału 0 do pozostałych kanałów
                for channel in 1..<max(Int(copy.format.channelCount), 1) {
                    data[channel].update(from: data[0], count: count)
                }
            }
        } else if priming {
            return
        }
        lock.lock(); source.pending += 1; lock.unlock()
        source.player.scheduleBuffer(copy) { [weak self, weak source] in
            guard let self, let source else { return }
            self.lock.lock(); source.pending -= 1; self.lock.unlock()
        }
    }

    private static func copy(of source: AVAudioPCMBuffer) -> AVAudioPCMBuffer? {
        guard !source.format.isInterleaved,
              let destination = AVAudioPCMBuffer(pcmFormat: source.format, frameCapacity: source.frameLength),
              let src = source.floatChannelData,
              let dst = destination.floatChannelData else { return nil }
        destination.frameLength = source.frameLength
        let bytes = Int(source.frameLength) * MemoryLayout<Float>.size
        for channel in 0..<Int(source.format.channelCount) {
            memcpy(dst[channel], src[channel], bytes)
        }
        return destination
    }
}
