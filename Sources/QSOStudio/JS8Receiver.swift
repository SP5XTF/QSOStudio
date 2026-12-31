import Foundation

/// Odbiornik JS8: dźwięk z radia → 12 kHz → bufor z czasem UTC każdej próbki → dekodowanie każdej włączonej
/// prędkości po zakończeniu jej cyklu (Slow 30 s … Ultra 4 s). Pracuje na własnych kolejkach.
final class JS8Receiver: @unchecked Sendable {
    // MARK: Ustawienia (zmieniane z wątku głównego, czytane na kolejce)
    private let lock = NSLock()
    private var _active = false
    private var _speeds: Set<JS8Speed> = []

    /// Wywoływane po każdym cyklu, także gdy nic nie zdekodowano (`seconds` - czas dekodowania).
    var onDecodes: (@Sendable (_ speed: JS8Speed, _ slot: Date, _ frames: [JS8Frame], _ seconds: Double) -> Void)?

    func configure(active: Bool, speeds: Set<JS8Speed>) {
        lock.lock(); _active = active; _speeds = speeds; lock.unlock()
        queue.async { [self] in
            if !active { samples = []; anchor = nil; lastSlot = [:] }
            updateTimer(active)
        }
    }

    private var settings: (active: Bool, speeds: Set<JS8Speed>) {
        lock.lock(); defer { lock.unlock() }
        return (_active, _speeds)
    }

    // MARK: Stan kolejki odbioru
    private let queue = DispatchQueue(label: "qsostudio.js8.rx", qos: .userInitiated)
    private let decodeQueue = DispatchQueue(label: "qsostudio.js8.decode", qos: .utility)
    private let resampler = Resampler12k()
    private var samples: [Float] = []            // 12 kHz
    private var firstIndex: Int64 = 0            // indeks bezwzględny samples[0]
    private var totalOut: Int64 = 0              // liczba wszystkich próbek 12 kHz
    private var anchor: Double?                  // czas UNIX (s) próbki o indeksie 0
    private var lastChunkTime = 0.0
    private var lastSlot: [JS8Speed: Double] = [:]
    private var waiting: [JS8Speed: Int] = [:]   // cykle oczekujące na dekoder
    private var timer: DispatchSourceTimer?
    private static let keepSeconds = 34.0        // najdłuższy cykl (30 s) i zapas na opóźnienie dźwięku
    /// Po tylu sekundach od końca cyklu dźwięk na pewno już dotarł.
    private static let delay = 0.3

    deinit { timer?.cancel() }

    private func updateTimer(_ active: Bool) {
        if active, timer == nil {
            let t = DispatchSource.makeTimerSource(queue: queue)
            t.schedule(deadline: .now() + 0.2, repeating: 0.2)
            t.setEventHandler { [weak self] in self?.tick() }
            t.resume()
            timer = t
        } else if !active {
            timer?.cancel()
            timer = nil
        }
    }

    /// Wywoływane z wątku audio (sampleTap).
    func append(_ chunk: [Float], sampleRate: Double) {
        let now = Date().timeIntervalSince1970
        queue.async { self.ingest(chunk, rate: sampleRate, now: now) }
    }

    private func ingest(_ chunk: [Float], rate: Double, now: Double) {
        guard settings.active else { return }
        let out = resampler.process(chunk, rate: rate)
        guard !out.isEmpty else { return }
        samples.append(contentsOf: out)
        totalOut += Int64(out.count)
        // Czas próbki 0 jak w odbiorniku FT8: najwcześniejsze oszacowanie z bardzo powolnym powrotem.
        let estimate = now - Double(totalOut) / Resampler12k.outputRate
        if let a = anchor, abs(estimate - a) < 0.5, now - lastChunkTime < 1 {
            anchor = estimate < a ? estimate : a + (estimate - a) * 0.002
        } else {
            anchor = estimate                                  // początek albo przerwa w dźwięku
            firstIndex = totalOut - Int64(out.count)
            samples = out
        }
        lastChunkTime = now
        let excess = samples.count - Int(Self.keepSeconds * Resampler12k.outputRate)
        if excess > 12_000 {                                   // obcinane raz na sekundę, nie przy każdej porcji
            samples.removeFirst(excess)
            firstIndex += Int64(excess)
        }
    }

    // MARK: Dekodowanie po każdym cyklu

    private func tick() {
        let s = settings
        guard s.active, let anchor else { return }
        let now = Date().timeIntervalSince1970 - Self.delay
        // od najkrótszego cyklu: szybkie wiadomości nie czekają na wolne
        for speed in s.speeds.sorted(by: { $0.period < $1.period }) {
            let start = (now / speed.period).rounded(.down) * speed.period - speed.period   // cykl właśnie zakończony
            guard start != lastSlot[speed] else { continue }
            lastSlot[speed] = start
            guard waiting[speed, default: 0] < 2 else { continue }     // dekoder nie nadąża - pomiń, nie zbieraj zaległości
            guard let audio = slice(from: start, seconds: speed.period, anchor: anchor) else { continue }
            waiting[speed, default: 0] += 1
            let slot = Date(timeIntervalSince1970: start)
            decodeQueue.async { [weak self] in
                let started = Date()
                let frames = JS8Decoder.decode(audio, speed: speed, slot: slot)
                let seconds = Date().timeIntervalSince(started)
                self?.queue.async { self?.waiting[speed, default: 1] -= 1 }
                self?.onDecodes?(speed, slot, frames, seconds)
            }
        }
    }

    /// Dźwięk jednego cyklu; brakujące próbki to cisza. nil - za mało dźwięku (np. odsłuch włączony w połowie cyklu).
    private func slice(from start: Double, seconds: Double, anchor: Double) -> [Float]? {
        let count = Int(seconds * Resampler12k.outputRate)
        let offset = Int64(((start - anchor) * Resampler12k.outputRate).rounded()) - firstIndex
        let from = max(0, offset), to = min(Int64(samples.count), offset + Int64(count))
        guard to > from, Double(to - from) >= 0.6 * Double(count) else { return nil }
        var audio = [Float](repeating: 0, count: Int(from - offset))
        audio.append(contentsOf: samples[Int(from)..<Int(to)])
        audio.append(contentsOf: repeatElement(0, count: count - audio.count))
        return audio
    }
}
