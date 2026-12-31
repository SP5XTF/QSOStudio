import Foundation
import AVFoundation
import CoreAudio
import AudioGuard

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
        /// Odtwarzanie stereo z wejścia mono (BIN); nil - format wejścia.
        var stereo: AVAudioFormat?
        var inputIsMono = false
        /// Format wejścia, do którego podłączony jest odtwarzacz (pod blokadą AudioBridge).
        var rate = 0.0
        var channels: AVAudioChannelCount = 0
        var reconnecting = false
        /// Formaty z chwili startu - do dziennika.
        var details = ""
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

    init(label: String, startTimeout: Double = 30, retryDelays: [Double] = [0.3, 0.7, 1.5]) {
        self.retryDelays = retryDelays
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
    /// Odtwarzanie ma mieć dwa kanały, także gdy radio podaje mono (BIN). Działa od następnego uruchomienia toru.
    var wantsStereo: Bool {
        get { lock.lock(); defer { lock.unlock() }; return stereoWanted }
        set { lock.lock(); stereoWanted = newValue; lock.unlock() }
    }
    private var stereoWanted = false
    /// Działający tor odtwarza mono, a potrzebne jest stereo.
    var needsStereoRestart: Bool {
        lock.lock(); defer { lock.unlock() }
        guard stereoWanted, let path else { return false }
        return path.inputIsMono && path.stereo == nil
    }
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

    /// Przerwy przed kolejnymi próbami. Tuż po włączeniu radia macOS prawdopodobnie jeszcze ustala format jego dźwięku i odrzuca
    /// podłączenie odczytu - na nowym silniku chwilę później zwykle już nie.
    private let retryDelays: [Double]

    /// W kolejce `lane`.
    private func open(_ token: Int, inputID: AudioDeviceID, outputID: AudioDeviceID) throws {
        var attempt = 0
        while true {
            guard isCurrent(token) else { throw AudioError.superseded }
            guard AudioDevices.isAlive(inputID), AudioDevices.isAlive(outputID) else { throw AudioError.deviceNotReady }
            let new = Path(), began = CFAbsoluteTimeGetCurrent()
            do {
                try assemble(new, inputID: inputID, outputID: outputID, attempt: attempt)
                if attempt > 0 { AppLog.info("Audio", "dźwięk uruchomiony za \(attempt + 1). razem") }
                try activate(new, token)
                return
            } catch AudioError.superseded {
                throw AudioError.superseded
            } catch {
                discard(new)
                AppLog.warn("Audio", "uruchamianie dźwięku, próba \(attempt + 1): \(error.localizedDescription) [\(new.details)]")
                // powolna próba: system audio jest zajęty, przerwę wyznacza `AudioRecoveryPolicy`
                guard attempt < retryDelays.count, CFAbsoluteTimeGetCurrent() - began < 4 else {
                    throw (error as NSError).domain == QSOAudioExceptionDomain ? AudioError.deviceNotReady : error
                }
                Thread.sleep(forTimeInterval: retryDelays[attempt])
                attempt += 1
            }
        }
    }

    /// Składa i uruchamia oba silniki. Wywołania, które potrafią rzucić wyjątek Objective-C, idą przez `AudioGuard`.
    /// Nowy silnik zaczyna od domyślnego wejścia Maca i po wskazaniu innego urządzenia potrafi dalej podawać stary format
    /// (np. AirPods jako wejście systemu). Odczyt w formacie innym niż w urządzeniu macOS odrzuca, więc każda próba
    /// bierze go z innego źródła: urządzenie według silnika, Core Audio, wyjście węzła, wybór systemu.
    private func assemble(_ new: Path, inputID: AudioDeviceID, outputID: AudioDeviceID, attempt: Int) throws {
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
        new.details = "wybór wejścia"
        if let error = QSOAudioSetInput(capture, inputID) { throw error }
        let input = capture.inputNode
        let node = input.outputFormat(forBus: 0), hardware = input.inputFormat(forBus: 0)
        let rate = AudioDevices.sampleRate(inputID)
        new.details = "węzeł \(Int(node.sampleRate)) Hz / \(node.channelCount) kan., "
            + "silnik \(Int(hardware.sampleRate)) Hz / \(hardware.channelCount) kan., urządzenie \(Int(rate)) Hz"
        let reported = hardware.sampleRate > 0 && hardware.channelCount > 0 ? hardware : node
        var format = node
        if attempt == 0 { format = reported }
        if attempt == 1, rate > 0, reported.channelCount > 0,
           let actual = AVAudioFormat(standardFormatWithSampleRate: rate, channels: reported.channelCount) { format = actual }
        guard format.sampleRate > 0, format.channelCount > 0 else { throw AudioError.badFormat }

        // odczyt zaraz po sprawdzeniu formatu - start odtwarzania trwa i format mógłby się w tym czasie zmienić
        if let error = QSOAudioInstallTap(input, 1024, attempt < 3 ? format : nil, { [weak self, weak new] buffer, _ in
            guard let self, let new else { return }
            self.forward(buffer, new)
        }) { throw error }
        new.input = input

        if let error = QSOAudioSetOutput(play, outputID) { throw error }
        play.attach(new.player)
        try connectPlayer(new, play, input: format)
        play.mainMixerNode.outputVolume = volume
        if let error = QSOAudioStart(play) { throw error }
        if let error = QSOAudioPlay(new.player, nil) { throw error }
        if let error = QSOAudioStart(capture) { throw error }
    }

    /// Odtwarzacz w formacie dźwięku z wejścia (mono z BIN - stereo).
    private func connectPlayer(_ target: Path, _ play: AVAudioEngine, input format: AVAudioFormat) throws {
        let mono = format.channelCount == 1
        let stereo = mono && wantsStereo ? AVAudioFormat(standardFormatWithSampleRate: format.sampleRate, channels: 2) : nil
        if let error = QSOAudioConnect(play, target.player, stereo ?? format) { throw error }
        lock.lock()
        target.inputIsMono = mono
        target.stereo = stereo
        target.rate = format.sampleRate
        target.channels = format.channelCount
        lock.unlock()
    }

    private func activate(_ new: Path, _ token: Int) throws {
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

    /// Wejście podaje dźwięk w innym formacie, niż zgłosiło przy starcie. Odtwarzacz nie przyjmuje takich buforów
    /// (wyjątek na wątku audio), więc podłączamy go od nowa, a do tego czasu dźwięk nie idzie do słuchawek.
    private func reconnectPlayer(_ target: Path, input format: AVAudioFormat) {
        lane.post { [weak self] in
            guard let self, let play = target.play else { return }
            self.lock.lock()
            let active = self.path === target
            self.lock.unlock()
            guard active else { return }
            AppLog.info("Audio", "wejście podaje \(Int(format.sampleRate)) Hz / \(format.channelCount) kan. - odtwarzanie podłączone od nowa [\(target.details)]")
            target.player.stop()
            do {
                try self.connectPlayer(target, play, input: format)
                if !play.isRunning, let error = QSOAudioStart(play) { throw error }
                if let error = QSOAudioPlay(target.player, nil) { throw error }
                self.lock.lock(); target.reconnecting = false; self.lock.unlock()
            } catch {                                          // `reconnecting` zostaje - bez prób przy każdym buforze
                AppLog.warn("Audio", "odtwarzanie: \(error.localizedDescription)")
            }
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
        let fits = source.rate == input.format.sampleRate && source.channels == input.format.channelCount
        let reconnect = stillActive && !fits && !source.reconnecting
        if reconnect { source.reconnecting = true }
        let stereo = source.stereo
        lock.unlock()
        if reconnect { reconnectPlayer(source, input: input.format) }
        guard stillActive, fits else { return }
        if queued > 8 { return }   // różnica zegarów urządzeń: gubimy nadmiar zamiast narastać opóźnienie

        guard let copy = Self.copy(of: buffer, as: stereo) else { return }
        if let data = copy.floatChannelData, copy.frameLength > 0 {
            let count = Int(copy.frameLength)
            let right = copy.format.channelCount > 1 ? data[1] : nil
            var processed = denoiser.process(data[0], right: right, count: count, sampleRate: copy.format.sampleRate)
            let written = denoiser.producedStereo ? 2 : 1                // BIN zapisał już prawy kanał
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
                    for channel in 0..<written { data[channel][i] *= fade }
                    fade = min(1, fade + step)
                }
                processed = true
                lock.lock(); fadeLevel = fade; lock.unlock()
            }
            if processed || remapped {
                // mono - wynik kanału 0 do pozostałych kanałów
                for channel in written..<max(Int(copy.format.channelCount), written) {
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

    /// `target`: format z większą liczbą kanałów - dodatkowe dostają kanał 0.
    private static func copy(of source: AVAudioPCMBuffer, as target: AVAudioFormat? = nil) -> AVAudioPCMBuffer? {
        let format = target ?? source.format
        guard !source.format.isInterleaved,
              let destination = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: source.frameLength),
              let src = source.floatChannelData,
              let dst = destination.floatChannelData else { return nil }
        destination.frameLength = source.frameLength
        let bytes = Int(source.frameLength) * MemoryLayout<Float>.size
        let channels = Int(source.format.channelCount)
        for channel in 0..<Int(format.channelCount) {
            memcpy(dst[channel], src[channel < channels ? channel : 0], bytes)
        }
        return destination
    }
}
