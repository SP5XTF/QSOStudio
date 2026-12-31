import Foundation
import Accelerate

// Etapy odsłuchu wzorowane na działaniu filtrów z Thetis (SNB, BIN, blokada szumów SSB). Algorytmy napisane od nowa
// na podstawie publikacji - bez kodu Thetis / WDSP. Wszystko działa na wątku audio, w miejscu.

/// SNB: usuwa trzaski, odtwarzając zakłócony fragment z dźwięku przed nim i po nim (NB tylko go wycisza).
/// Model autoregresyjny (LPC) i odtworzenie próbek metodą najmniejszych kwadratów: Janssen, Veldhuis, Vries 1986,
/// Godsill i Rayner 1998. Trzask to miejsce, którego nie przewiduje ani predykcja w przód, ani wstecz.
/// Praca przy ok. 12 kHz; poza naprawianymi fragmentami wyjście to oryginał opóźniony o ok. 23 ms.
final class ImpulseRepair {
    private static let order = 24
    private static let length = 384                  // okno analizy (32 ms)
    private static let hop = 96                      // krok (8 ms)
    private static let tail = 128                    // dźwięk po naprawianym miejscu (najdłuższy trzask + model)
    private static let lead = 24                     // zapas przed miejscem wykrycia (początek trzasku bywa cichszy)
    private static let longest = 96                  // dłuższe zakłócenie (ponad 8 ms) zostaje bez zmian
    private static let threshold = 4.0
    private static let lowThreshold = 2.25

    private let factor: Int
    private let taps: [Float]                        // dolnoprzepustowy 5 kHz (w dół i w górę)
    private var input: [Float]                       // historia wejścia dla filtra w dół (podwójny bufor)
    private var inputPosition = 0
    private var phase = 0
    private var frame: [Double]
    private var mask: [Float]
    private var incoming: [Double] = []
    private var ready: [Double]                      // naprawione próbki 12 kHz i maska do wydania
    private var readyMask: [Float]
    private var readyIndex = 0
    private var upHistory: [Float]                   // ostatnie próbki 12 kHz dla filtra w górę
    private var delay: [Float]
    private var delayPosition = 0
    private var blend: Float = 0
    private var blendTarget: Float = 0
    private var maskLine: [Float]                    // maska opóźniona jak filtr w górę
    private var maskPosition = 0
    private let ramp: Float
    /// Liczba naprawionych trzasków (testy).
    private(set) var repairs = 0

    let latency: Int

    init(sampleRate: Double) {
        factor = max(1, Int((sampleRate / 12_000).rounded()))
        let half = factor == 1 ? 0 : 12 * factor
        let count = 2 * half + 1
        if factor == 1 {
            taps = [1]
        } else {
            let cutoff = 5_000 / sampleRate, beta = 6.0, norm = ListeningFilters.besselI0(beta)
            let raw = (0..<count).map { i -> Double in
                let n = Double(i - half), r = n / Double(half)
                let sinc = n == 0 ? 2 * cutoff : sin(2 * .pi * cutoff * n) / (.pi * n)
                return sinc * ListeningFilters.besselI0(beta * max(0, 1 - r * r).squareRoot()) / norm
            }
            let sum = raw.reduce(0, +)
            taps = raw.map { Float($0 / sum) }
        }
        input = [Float](repeating: 0, count: 2 * count)
        frame = [Double](repeating: 0, count: Self.length)
        mask = [Float](repeating: 0, count: Self.length)
        ready = [Double](repeating: 0, count: Self.hop)
        readyMask = [Float](repeating: 0, count: Self.hop)
        upHistory = [Float](repeating: 0, count: (count - 1) / factor + 1)
        latency = 2 * half + factor * (Self.hop + Self.tail + Self.lead)
        delay = [Float](repeating: 0, count: latency + 1)
        maskLine = [Float](repeating: 0, count: half + 1)
        ramp = Float(1 / max(1, sampleRate * 0.0003))
    }

    func process(_ samples: UnsafeMutablePointer<Float>, count: Int) {
        let n = taps.count
        for i in 0..<count {
            let x = samples[i]
            input[inputPosition] = x
            input[inputPosition + n] = x
            inputPosition = (inputPosition + 1) % n
            if phase == 0 { tick() }
            // w górę: gałąź polifazowa filtra
            var up: Float = 0
            var k = phase, j = upHistory.count - 1
            while k < n, j >= 0 {
                up += taps[k] * upHistory[j]
                k += factor
                j -= 1
            }
            up *= Float(factor)
            phase = (phase + 1) % factor

            maskLine[maskPosition] = blendTarget
            maskPosition = (maskPosition + 1) % maskLine.count
            let wanted = maskLine[maskPosition]
            blend += max(-ramp, min(ramp, wanted - blend))

            delay[delayPosition] = x
            delayPosition = (delayPosition + 1) % delay.count
            let dry = delay[delayPosition]
            samples[i] = blend == 0 ? dry : dry + blend * (up - dry)
        }
    }

    /// Jedna próbka 12 kHz.
    private func tick() {
        let n = taps.count
        var down: Float = 0
        for k in 0..<n { down += taps[k] * input[inputPosition + k] }
        upHistory.removeFirst()
        upHistory.append(Float(ready[readyIndex]))
        blendTarget = readyMask[readyIndex]
        readyIndex += 1
        incoming.append(Double(down))
        if incoming.count == Self.hop {
            frame.removeFirst(Self.hop)
            frame.append(contentsOf: incoming)
            mask.removeFirst(Self.hop)
            mask.append(contentsOf: [Float](repeating: 0, count: Self.hop))
            incoming.removeAll(keepingCapacity: true)
            repair()
            let start = Self.length - Self.tail - Self.hop - Self.lead
            for k in 0..<Self.hop {
                ready[k] = frame[start + k]
                // maska szersza o 2 próbki - przejście na odtworzony dźwięk kończy się przed trzaskiem
                var m: Float = 0
                for q in max(0, start + k - 4)...(start + k + 4) { m = max(m, mask[q]) }
                readyMask[k] = m
            }
            readyIndex = 0
        }
    }

    // MARK: - Wykrywanie i naprawa

    private func repair() {
        let length = Self.length
        // granica obcięcia dla pierwszego modelu: trzask nie może go zdominować
        let sorted = frame.map(abs).sorted()
        let typical = sorted[length / 2]
        guard sorted[length - 1] > 1e-6 else { return }
        let limit = max(4 * typical, 1e-7)
        guard let first = Self.model(frame.map { min(max($0, -limit), limit) }) else { return }
        guard let gaps = detect(first), !gaps.isEmpty else { return }
        // drugi model z dźwięku już bez trzasków - dokładniejsze odtworzenie
        var trial = frame
        for gap in gaps { Self.interpolate(&trial, gap, first) }
        let second = Self.model(trial) ?? first
        for gap in gaps {
            var fixed = frame
            for other in gaps { for k in other { fixed[k] = trial[k] } }
            Self.interpolate(&fixed, gap, second)
            // trzask dodaje energię - gdy odtworzony fragment nie jest wyraźnie cichszy, to nie był trzask
            var before = 0.0, after = 0.0, change = 0.0
            for k in gap {
                before += frame[k] * frame[k]
                after += fixed[k] * fixed[k]
                change += (frame[k] - fixed[k]) * (frame[k] - fixed[k])
            }
            guard after.isFinite, before > 1.5 * after, change > 0 else { continue }
            for k in gap { frame[k] = fixed[k]; mask[k] = 1 }
            repairs += 1
        }
    }

    /// Miejsca trzasków zaczynające się w bieżącym kroku. nil - brak danych.
    private func detect(_ a: [Double]) -> [Range<Int>]? {
        let p = Self.order, length = Self.length
        var both = [Double](repeating: 0, count: length)
        for n in p..<(length - p) {
            var forward = frame[n], backward = frame[n]
            for k in 1...p { forward += a[k] * frame[n - k]; backward += a[k] * frame[n + k] }
            both[n] = min(abs(forward), abs(backward))
        }
        let sorted = both[p..<(length - p)].sorted()
        let scale = max(sorted[sorted.count / 2] / 0.47, 1e-9)       // mediana min(|e|,|e'|) szumu gaussowskiego
        let zone = (length - Self.tail - Self.hop)..<(length - Self.tail)
        var gaps: [Range<Int>] = []
        var n = zone.lowerBound
        while n < zone.upperBound {
            guard both[n] > Self.threshold * scale, mask[n] == 0 else { n += 1; continue }
            // rozszerzenie na całe zakłócenie: przerwy do 6 próbek należą do tego samego trzasku
            // próg końca rośnie z siłą trzasku - inaczej sąsiednie drgnienia głosu zlewałyby się z nim w za długi fragment
            var peak = both[n]
            for k in n..<min(n + 24, length - p) { peak = max(peak, both[k]) }
            let edge = max(Self.lowThreshold * scale, 0.1 * peak)
            var low = n, high = n, quiet = 0, q = n + 1
            while q < length - p, quiet <= 6 {
                if both[q] > edge { high = q; quiet = 0 } else { quiet += 1 }
                q += 1
            }
            quiet = 0; q = n - 1
            while q >= p, quiet <= 6, mask[q] == 0 {
                if both[q] > edge { low = q; quiet = 0 } else { quiet += 1 }
                q -= 1
            }
            // początek wydany w poprzednim kroku jest już nie do zmiany
            low = max(low - 3, zone.lowerBound - Self.lead)
            high = min(high + 3, length - p - 1)
            if high - low + 1 <= Self.longest {
                if let last = gaps.last, low <= last.upperBound { low = last.lowerBound; gaps.removeLast() }
                if high - low + 1 <= Self.longest { gaps.append(low..<(high + 1)) }
            }
            n = high + 1
        }
        return gaps
    }

    /// Współczynniki predykcji (autokorelacja z oknem Hanna, Levinson-Durbin), a[0] = 1.
    private static func model(_ x: [Double]) -> [Double]? {
        let p = order, n = x.count
        var w = x
        for i in 0..<n { w[i] *= 0.5 - 0.5 * cos(2 * .pi * (Double(i) + 0.5) / Double(n)) }
        var r = [Double](repeating: 0, count: p + 1)
        for lag in 0...p {
            var sum = 0.0
            for i in lag..<n { sum += w[i] * w[i - lag] }
            r[lag] = sum
        }
        guard r[0] > 1e-14 else { return nil }
        r[0] *= 1.0001                                               // dźwięk z radia nie ma nic powyżej 3 kHz
        var a = [Double](repeating: 0, count: p + 1)
        a[0] = 1
        var error = r[0]
        for i in 1...p {
            var acc = r[i]
            for j in 1..<max(i, 1) { acc += a[j] * r[i - j] }
            let k = -acc / error
            var next = a
            for j in 1..<max(i, 1) { next[j] = a[j] + k * a[i - j] }
            next[i] = k
            a = next
            error *= 1 - k * k
            guard error > 0 else { return nil }
        }
        return a
    }

    /// Nieznane próbki, dla których błąd predykcji w całym otoczeniu jest najmniejszy (układ równań, Cholesky).
    private static func interpolate(_ x: inout [Double], _ gap: Range<Int>, _ a: [Double]) {
        let p = order, m = gap.count
        var b = [Double](repeating: 0, count: p + 1)
        for lag in 0...p { for j in 0...(p - lag) { b[lag] += a[j] * a[j + lag] } }
        var rhs = [Double](repeating: 0, count: m)
        for i in 0..<m {
            let n = gap.lowerBound + i
            for lag in 1...p {
                if n - lag < gap.lowerBound, n - lag >= 0 { rhs[i] -= b[lag] * x[n - lag] }
                if n + lag >= gap.upperBound, n + lag < x.count { rhs[i] -= b[lag] * x[n + lag] }
            }
        }
        // macierz wstęgowa, symetryczna, dodatnio określona
        var l = [Double](repeating: 0, count: m * m)
        for i in 0..<m {
            for j in max(0, i - p)...i {
                var sum = b[i - j] * (i == j ? 1.000001 : 1)
                for k in max(0, i - p)..<max(j, max(0, i - p)) { sum -= l[i * m + k] * l[j * m + k] }
                if i == j {
                    guard sum > 0 else { return }
                    l[i * m + i] = sum.squareRoot()
                } else {
                    l[i * m + j] = sum / l[j * m + j]
                }
            }
        }
        for i in 0..<m {
            for k in max(0, i - p)..<i { rhs[i] -= l[i * m + k] * rhs[k] }
            rhs[i] /= l[i * m + i]
        }
        for i in stride(from: m - 1, through: 0, by: -1) {
            for k in (i + 1)..<max(min(m, i + p + 1), i + 1) { rhs[i] -= l[k * m + i] * rhs[k] }
            rhs[i] /= l[i * m + i]
        }
        for i in 0..<m { x[gap.lowerBound + i] = rhs[i] }
    }
}

/// BIN: rozkłada dźwięk w słuchawkach według wysokości tonu - niższe niż ton CW w lewo, wyższe w prawo, ton CW
/// w środku. Dwa filtry FIR o liniowej fazie i tym samym opóźnieniu (ok. 11 ms), różne tylko wzmocnieniem, więc
/// po zmiksowaniu na głośnik nic się nie znosi.
final class BinauralSpread {
    /// Odległość od tonu CW, przy której sygnał jest już skrajnie z boku.
    static let span = 300.0
    /// Najcichszy kanał na skraju (-20 dB) - całkiem jednostronny dźwięk męczy.
    static let floor = 0.1

    private let rate: Double
    private let count: Int
    private var pitch: Double
    private var left: [Float]
    private var right: [Float]
    private var history: [Float]
    private var work: [Float] = []
    private var scratch: [Float] = []

    init(sampleRate: Double, pitch: Double) {
        rate = sampleRate
        count = 2 * Int(sampleRate * 0.0106) + 1
        self.pitch = pitch
        (left, right) = Self.design(pitch: pitch, rate: sampleRate, count: count)
        history = [Float](repeating: 0, count: count - 1)
    }

    /// Wzmocnienia kanałów dla częstotliwości: środek 1 / 1, z boku ściszany jest tylko dalszy kanał.
    static func gains(at hz: Double, pitch: Double) -> (left: Double, right: Double) {
        let side = min(max((hz - pitch) / span, -1), 1)
        let far = 1 - (1 - floor) * sin(abs(side) * .pi / 2)
        return side < 0 ? (1, far) : (far, 1)
    }

    private static func design(pitch: Double, rate: Double, count: Int) -> ([Float], [Float]) {
        // charakterystyka = wartość powyżej pasma przejścia + różnica poniżej niego (całka co 10 Hz)
        let middle = (count - 1) / 2, step = 10.0
        let top = pitch + span, high = gains(at: top, pitch: pitch)
        let points = stride(from: step / 2, to: top, by: step).map { f -> (w: Double, l: Double, r: Double) in
            let g = gains(at: f, pitch: pitch)
            return (2 * .pi * f / rate, g.left - high.left, g.right - high.right)
        }
        var l = [Float](repeating: 0, count: count), r = l
        for n in 0...middle {
            var a = 0.0, b = 0.0
            for point in points {
                let c = cos(point.w * Double(n))
                a += point.l * c
                b += point.r * c
            }
            let window = 0.5 + 0.5 * cos(.pi * Double(n) / Double(middle + 1))
            let k = 2 * step / rate * window
            a = a * k + (n == 0 ? high.left : 0)
            b = b * k + (n == 0 ? high.right : 0)
            l[middle + n] = Float(a); l[middle - n] = Float(a)
            r[middle + n] = Float(b); r[middle - n] = Float(b)
        }
        return (l, r)
    }

    /// `samples` - wejście mono i wyjście lewe, `output` - wyjście prawe.
    func process(_ samples: UnsafeMutablePointer<Float>, right output: UnsafeMutablePointer<Float>, count frames: Int, pitch wanted: Double) {
        guard frames > 0 else { return }
        work.removeAll(keepingCapacity: true)
        work.append(contentsOf: history)
        work.append(contentsOf: UnsafeBufferPointer(start: samples, count: frames))
        history.removeAll(keepingCapacity: true)
        history.append(contentsOf: work.suffix(count - 1))
        convolve(left, samples, frames)
        convolve(right, output, frames)
        // ton CW się przesunął: nowe filtry wchodzą płynnie w jednym buforze
        guard abs(wanted - pitch) > 15 else { return }
        pitch = wanted
        (left, right) = Self.design(pitch: wanted, rate: rate, count: count)
        if scratch.count < frames { scratch = [Float](repeating: 0, count: frames) }
        for (taps, target) in [(left, samples), (right, output)] {
            scratch.withUnsafeMutableBufferPointer { next in
                convolve(taps, next.baseAddress!, frames)
                for i in 0..<frames {
                    let t = Float(i + 1) / Float(frames)
                    target[i] += t * (next[i] - target[i])
                }
            }
        }
    }

    private func convolve(_ taps: [Float], _ target: UnsafeMutablePointer<Float>, _ frames: Int) {
        vDSP_conv(work, 1, taps, 1, target, 1, vDSP_Length(frames), vDSP_Length(count))      // filtr symetryczny
    }
}

/// Blokada szumów dla SSB: przepuszcza dźwięk, gdy słychać głos. Nie patrzy na poziom (AGC radia wyrównuje szum
/// z mową), tylko na okresowość głosu: 80-350 drgań na sekundę powtarzających się w kolejnych 40 ms. Liczy się na
/// sygnale zespolonym, więc działa też przy niedokładnym dostrojeniu do stacji SSB.
final class VoiceSquelch {
    private let factor: Int
    private let innerRate: Double
    private let tapsRe: [Float], tapsIm: [Float]
    private var input: [Float]
    private var inputPosition = 0
    private var phase = 0
    private let window: Int, hop: Int, minLag: Int, maxLag: Int
    private var re: [Float], im: [Float]
    private var fresh = 0
    private var warmUp = 30                          // 0,3 s od włączenia: filtry i radio dopiero ruszają
    private var recent: [(score: Float, lag: Int)] = []
    private var hold = 0
    private let holdTicks: Int

    private var delay: [Float]
    private var delayPosition = 0
    private var gain: Float = 0
    private let attack: Float, release: Float
    private(set) var isOpen = false
    /// Ostatni wynik (0…1) - do testów i strojenia progu.
    private(set) var score: Float = 0

    /// Czas, o który dźwięk jest opóźniony, żeby nie ucinać początku wypowiedzi.
    static let lookahead = 0.09
    static let hang = 0.9

    init(sampleRate: Double) {
        factor = max(1, Int((sampleRate / 8_000).rounded()))
        innerRate = sampleRate / Double(factor)
        let half = Int(sampleRate * 0.0015), count = 2 * half + 1
        // filtr zespolony 250-2950 Hz: tylko dodatnie częstotliwości
        let cutoff = 1_350 / sampleRate, center = 1_600 / sampleRate
        var a = [Float](), b = [Float]()
        for i in 0..<count {
            let n = Double(i - half)
            let sinc = n == 0 ? 2 * cutoff : sin(2 * .pi * cutoff * n) / (.pi * n)
            let w = 0.54 + 0.46 * cos(.pi * n / Double(half))
            a.append(Float(sinc * w * cos(2 * .pi * center * n)))
            b.append(Float(sinc * w * sin(2 * .pi * center * n)))
        }
        tapsRe = a; tapsIm = b
        input = [Float](repeating: 0, count: 2 * count)
        window = Int(innerRate * 0.04)
        hop = Int(innerRate * 0.01)
        minLag = Int(innerRate / 350)
        maxLag = Int(innerRate / 80)
        re = [Float](repeating: 0, count: window + maxLag)
        im = re
        holdTicks = Int(Self.hang / 0.01)
        delay = [Float](repeating: 0, count: max(1, Int(sampleRate * Self.lookahead)))
        attack = Float(1 / (sampleRate * 0.015))
        release = Float(1 / (sampleRate * 0.15))
    }

    /// Próg okresowości dla czułości 0…1: im większa, tym słabsza stacja otwiera (i tym częściej sam szum).
    static func threshold(sensitivity: Double) -> Float { Float(0.62 - 0.34 * min(max(sensitivity, 0), 1)) }

    /// Ocena dźwięku sprzed redukcji szumu (redukcja szumu sama tworzy okresowe resztki).
    func analyze(_ samples: UnsafePointer<Float>, count: Int, sensitivity: Double) {
        let n = tapsRe.count
        for i in 0..<count {
            input[inputPosition] = samples[i]
            input[inputPosition + n] = samples[i]
            inputPosition = (inputPosition + 1) % n
            phase += 1
            guard phase >= factor else { continue }
            phase = 0
            var x: Float = 0, y: Float = 0
            for k in 0..<n {
                x += tapsRe[k] * input[inputPosition + k]
                y += tapsIm[k] * input[inputPosition + k]
            }
            re.append(x); im.append(y)
            fresh += 1
            if fresh == hop {
                fresh = 0
                re.removeFirst(hop); im.removeFirst(hop)
                decide(Self.threshold(sensitivity: sensitivity))
            }
        }
    }

    private func decide(_ threshold: Float) {
        let start = maxLag
        var energy: Float = 0
        for i in start..<(start + window) { energy += re[i] * re[i] + im[i] * im[i] }
        var best: Float = 0, bestLag = 0, least: Float = 1
        if energy > 1e-9 {
            var past: Float = 0
            for i in (start - minLag)..<(start - minLag + window) { past += re[i] * re[i] + im[i] * im[i] }
            for lag in minLag...maxLag {
                var x: Float = 0, y: Float = 0
                for i in start..<(start + window) {
                    x += re[i] * re[i - lag] + im[i] * im[i - lag]
                    y += im[i] * re[i - lag] - re[i] * im[i - lag]
                }
                let value = past > 0.01 * energy ? (x * x + y * y) / (energy * past) : 0   // głos dopiero się zaczyna
                if value > best { best = value; bestLag = lag }
                least = min(least, value)
                if lag < maxLag {                                    // okno przesunięte o próbkę w przeszłość
                    let add = start - lag - 1, drop = start - lag - 1 + window
                    past += re[add] * re[add] + im[add] * im[add] - re[drop] * re[drop] - im[drop] * im[drop]
                }
            }
        }
        // nośna i gwizd są podobne do siebie przy każdym opóźnieniu, a głos tylko co okres - liczy się wyrazistość szczytu
        let peak = best.squareRoot(), valley = energy > 1e-9 ? least.squareRoot() : 0
        let even = max(0, valley - 0.15)
        score = peak - 0.6 * even - 0.5 * even * even
        // ta sama wysokość głosu 30 ms wcześniej - w szumie najlepsze opóźnienie skacze przypadkowo
        recent.append((score, bestLag))
        if recent.count > 4 { recent.removeFirst() }
        let earlier = recent[0]
        let steady = recent.count == 4 && abs(earlier.lag - bestLag) * 8 <= bestLag
        let needed = isOpen ? threshold * 0.93 : threshold
        if warmUp > 0 { warmUp -= 1 } else if steady, score > needed, earlier.score > needed { hold = holdTicks } else if hold > 0 { hold -= 1 }
        isOpen = hold > 0
    }

    /// Bramka na końcu toru (po wyrównaniu głośności, które inaczej podkręcałoby ciszę).
    func gate(_ samples: UnsafeMutablePointer<Float>, count: Int) {
        for i in 0..<count {
            let out = delay[delayPosition]
            delay[delayPosition] = samples[i]
            delayPosition = (delayPosition + 1) % delay.count
            gain = isOpen ? min(1, gain + attack) : max(0, gain - release)
            samples[i] = out * gain
        }
    }
}
