import Foundation

// Filtry odsłuchu na sygnałach wytworzonych w teście: szum, sztuczny głos (tony harmoniczne z formantami), CW, trzaski.
setvbuf(stdout, nil, _IONBF, 0)
func L(_ key: String, _ args: Any...) -> String { key }
var passed = 0, failed = 0
func check(_ ok: Bool, _ name: String) { if ok { passed += 1; print("  ✓ \(name)") } else { failed += 1; print("  ✗ \(name)") } }

struct Random: RandomNumberGenerator {
    var s: UInt64
    mutating func next() -> UInt64 { s &+= 0x9E3779B97F4A7C15; var z = s; z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9; z = (z ^ (z >> 27)) &* 0x94D049BB133111EB; return z ^ (z >> 31) }
    mutating func normal() -> Float { Float((-2 * log(Double.random(in: 1e-12..<1, using: &self))).squareRoot() * cos(2 * .pi * Double.random(in: 0..<1, using: &self))) }
}
var random = Random(s: 7)
func rms(_ x: ArraySlice<Float>) -> Double { (x.reduce(0.0) { $0 + Double($1) * Double($1) } / Double(max(x.count, 1))).squareRoot() + 1e-12 }
func dB(_ a: Double) -> Double { 20 * log10(a) }
/// Pasmo dźwięku z radia SSB.
func radio(_ x: [Float], _ rate: Double, low: Double = 300, high: Double = 2800) -> [Float] {
    var y = x
    let f = ListeningFilters()
    y.withUnsafeMutableBufferPointer { f.processBand($0.baseAddress!, count: x.count, low: low, high: high, rate: rate) }
    return y
}
func noise(_ seconds: Double, _ rate: Double, level: Double = 0.05, low: Double = 300, high: Double = 2800) -> [Float] {
    let y = radio((0..<Int(seconds * rate)).map { _ in random.normal() }, rate, low: low, high: high), k = Float(level / rms(y[...]))
    return y.map { $0 * k }
}
/// Głos: sylaby po 0,2 s z przerwami, ton podstawowy 110-150 Hz; `shift` - niedokładne dostrojenie (Hz).
func voice(_ seconds: Double, _ rate: Double, level: Double = 0.1, shift: Double = 0) -> [Float] {
    var phase = 0.0
    var y = [Float](repeating: 0, count: Int(seconds * rate))
    for i in y.indices {
        let t = Double(i) / rate, f0 = 130 + 20 * sin(2 * .pi * 0.7 * t)
        phase += f0 / rate
        let syllable = max(0, sin(2 * .pi * 2.5 * t)), formant = 500 + 250 * sin(2 * .pi * 1.1 * t)
        guard syllable > 0 else { continue }
        var s = 0.0
        for h in 1...20 {
            let f = Double(h) * f0
            let a = 1 / (1 + pow((f - formant) / 120, 2)) + 0.4 / (1 + pow((f - 1500) / 200, 2)) + 0.03
            s += a * cos(2 * .pi * (Double(h) * phase + shift * t) + Double(h * h))
        }
        y[i] = Float(s * syllable)
    }
    y = radio(y, rate)
    let k = Float(level / rms(y[...]))
    return y.map { $0 * k }
}
func add(_ a: [Float], _ b: [Float]) -> [Float] { zip(a, b).map { $0 + $1 } }
func config(_ edit: (inout AudioDenoiser.Config) -> Void) -> AudioDenoiser.Config {
    var c = AudioDenoiser.Config(); c.voiceBand = false; c.agc = false; edit(&c); return c
}
struct Result { var left: [Float], right: [Float], open: [Bool], stereo: Bool }
func run(_ x: [Float], _ rate: Double, _ c: AudioDenoiser.Config, block: Int = 1024) -> Result {
    let d = AudioDenoiser(); d.setConfig(c)
    var r = Result(left: x, right: [Float](repeating: 0, count: x.count), open: [], stereo: false)
    var i = 0
    while i < x.count {
        let n = min(block, x.count - i)
        r.left.withUnsafeMutableBufferPointer { l in r.right.withUnsafeMutableBufferPointer { p in
            _ = d.process(l.baseAddress! + i, right: p.baseAddress! + i, count: n, sampleRate: rate) } }
        r.open.append(d.squelchOpen == true); r.stereo = d.producedStereo
        i += n
    }
    return r
}
func share(_ o: ArraySlice<Bool>) -> Double { Double(o.filter { $0 }.count) / Double(max(o.count, 1)) }

// MARK: SNB
for rate in [48_000.0, 44_100, 16_000] {
    let clean = add(voice(6, rate), noise(6, rate, level: 0.01)), late = ImpulseRepair(sampleRate: rate).latency
    let same = run(clean, rate, config { $0.snb = true }).left
    let error = zip(same[late...], clean).map { $0 - $1 }
    check(dB(rms(error[...]) / rms(clean[...])) < -35, "SNB \(Int(rate)) Hz: głos bez trzasków przechodzi bez zmian (\(Int(dB(rms(error[...]) / rms(clean[...])))) dB)")
    // osiem trzasków po 0,8 ms na sekundę, cztery razy głośniejsze niż sztuczny głos (sam
    // jest ciągiem impulsów, trudniejszym niż prawdziwa mowa); mediana dla trzasków na głosie
    var clicks = [Float](repeating: 0, count: clean.count)
    let places = Array(stride(from: Int(rate / 5), to: clean.count - Int(rate / 5), by: Int(rate * 0.13)))
    for p in places { for k in 0..<Int(rate * 0.0008) { clicks[p + k] = random.normal() } }
    let filterDelay = (ListeningFilters.tapCount - 1) / 2
    clicks = radio(clicks, rate)
    let loud = clean.map(abs).max()! * 4 / clicks.map(abs).max()!
    clicks = clicks.map { $0 * loud }
    let dirty = add(clean, clicks)
    func gain(_ c: AudioDenoiser.Config, _ delay: Int) -> Double {
        let y = Array(run(dirty, rate, c).left[delay...]), side = Int(rate * 0.01)
        let each = places.filter { p in
            p + filterDelay + side + delay < clean.count && rms(clean[(p + filterDelay - side)..<(p + filterDelay + side)]) > 0.08
        }.map { p -> Double in
            let r = (p + filterDelay - side)..<(p + filterDelay + side)
            return dB(rms(clicks[r]) / rms(zip(y[r], clean[r]).map { $0 - $1 }[...]))
        }
        return each.sorted()[each.count / 2]
    }
    let snb = gain(config { $0.snb = true }, late), nb = gain(config { $0.nb = true }, Int(rate * 0.002))
    check(snb > nb + 3, String(format: "SNB %.0f Hz: trzaski słabsze o %.0f dB (NB: %.0f dB)", rate, snb, nb))
}
do {
    let rate = 48_000.0, late = ImpulseRepair(sampleRate: rate).latency
    let cw = (0..<Int(4 * rate)).map { i -> Float in
        let t = Double(i) / rate, k = t.truncatingRemainder(dividingBy: 0.12)
        let edge = min(max(min(k / 0.005, (0.06 - k) / 0.005), 0), 1)
        return Float(0.2 * edge * sin(2 * .pi * 700 * t))
    }
    let x = add(cw, noise(4, rate, level: 0.01)), y = run(x, rate, config { $0.snb = true }).left
    check(dB(rms(zip(y[late...], x).map { $0 - $1 }[...]) / rms(x[...])) < -35, "SNB nie psuje telegrafii")
    let z = run([Float](repeating: 0, count: 48_000), rate, config { $0.snb = true; $0.squelch = true; $0.level = .nr4; $0.binaural = true })
    check(z.left.allSatisfy { $0.isFinite && abs($0) < 1e-6 }, "cisza na wejściu: cisza na wyjściu")
}

do {
    let rate = 48_000.0, x = [Float](repeating: 0, count: 24_000) + noise(2, rate)
    check(dB(rms(run(x, rate, config { $0.nb = true }).left[48_000...]) / rms(x[48_000...])) > -1, "NB: po cyfrowej ciszy dźwięk wraca")
}

// MARK: BIN
do {
    let rate = 48_000.0
    func levels(_ hz: Double, pitch: Double = 700, after: Double? = nil) -> (Double, Double) {
        let x = (0..<48_000).map { Float(0.1 * sin(2 * .pi * hz * Double($0) / rate)) }
        let r = run(x, rate, config { $0.binaural = true; $0.binauralPitch = pitch })
        return (dB(rms(r.left[24_000...]) / rms(x[...])), dB(rms(r.right[24_000...]) / rms(x[...])))
    }
    let c = levels(700), l = levels(450), h = levels(950), other = levels(600, pitch: 600)
    check(abs(c.0 - c.1) < 0.1 && c.0 > -1.5, "BIN: ton CW w środku, tak samo głośny")
    check(abs(l.0) < 0.5 && l.1 < -10 && abs(h.1) < 0.5 && h.0 < -10, String(format: "BIN: 450 Hz z lewej (%.0f dB w prawym), 950 Hz z prawej (%.0f dB w lewym)", l.1, h.0))
    check(abs(other.0 - other.1) < 0.1, "BIN: środek według ustawionego tonu")
    // przestrojenie w trakcie: bez trzasku
    let d = AudioDenoiser(); var peak: Float = 0, last: Float = 0
    for b in 0..<60 {
        d.setConfig(config { $0.binaural = true; $0.binauralPitch = b < 30 ? 700 : 800 })
        var x = (0..<1024).map { Float(0.1 * sin(2 * .pi * 750 * Double(b * 1024 + $0) / rate)) }, r = x
        _ = d.process(&x, right: &r, count: 1024, sampleRate: rate)
        for v in r where b > 5 { peak = max(peak, abs(v - last)); last = v }
        last = r[1023]
    }
    check(peak < 0.012, "BIN: zmiana tonu CW bez trzasku")
    var x = [Float](repeating: 0.1, count: 512)
    let m = AudioDenoiser(); m.setConfig(config { $0.binaural = true })
    check(m.process(&x, count: 512, sampleRate: rate) && !m.producedStereo && x.allSatisfy { $0 == 0.1 }, "BIN bez drugiego kanału: dźwięk bez zmian")
}

// MARK: Blokada szumów
for rate in [48_000.0, 44_100, 16_000] {
    let sq = config { $0.squelch = true }
    for (name, low, high) in [("300-2800", 300.0, 2800.0), ("400-2000", 400, 2000), ("100-3500", 100, 3500)] {
        let r = run(noise(20, rate, low: low, high: high), rate, sq)
        check(share(r.open[...]) == 0 && rms(r.left[...]) < 1e-6, "blokada \(Int(rate)) Hz: 20 s szumu \(name) Hz - cisza")
    }
}
do {
    let rate = 48_000.0, sq = config { $0.squelch = true }, start = Int(3 * rate) / 1024
    for (name, level, shift) in [("stacja 10 dB nad szumem", 0.158, 0.0), ("stacja równa szumowi", 0.05, 0), ("dostrojenie o 120 Hz obok", 0.158, 120)] {
        let x = add(noise(9, rate), [Float](repeating: 0, count: Int(3 * rate)) + voice(6, rate, level: level, shift: shift))
        let r = run(x, rate, sq), first = r.open.firstIndex(of: true).map { Double($0 - start) * 1024 / rate } ?? 99
        check(share(r.open[..<start]) == 0 && first < 0.35 && share(r.open[(start + 20)...]) > 0.95, String(format: "blokada: %@ - otwarta po %.2f s i nie tnie słów", name, first))
    }
    // AGC radia: szum tak samo głośny jak mowa
    let after = add(noise(8, rate, level: 0.1), voice(3, rate, level: 0.3) + [Float](repeating: 0, count: Int(5 * rate)))
    let r = run(after, rate, sq)
    check(rms(r.left[Int(5 * rate)...]) < 1e-6, "blokada: po końcu nadawania cisza najpóźniej po 2 s")
    for level in [0.05, 0.5] {
        let tone = add(noise(5, rate), (0..<Int(5 * rate)).map { Float(level * 1.41 * sin(2 * .pi * 900 * Double($0) / rate)) })
        check(share(run(tone, rate, sq).open[...]) == 0, "blokada: nośna \(level > 0.1 ? "dużo silniejsza od szumu" : "równa szumowi") nie otwiera")
    }
    let weak = add(noise(6, rate), voice(6, rate, level: 0.025))
    check(share(run(weak, rate, config { $0.squelch = true; $0.squelchSensitivity = 0.9 }).open[...]) > share(run(weak, rate, config { $0.squelch = true; $0.squelchSensitivity = 0.1 }).open[...]) + 0.05, "blokada: większa czułość przepuszcza słabszą stację")
}

// MARK: NR4 i cały tor
do {
    let rate = 48_000.0, quiet = [Float](repeating: 0, count: Int(4 * rate))
    let x = add(noise(10, rate, level: 0.05), quiet + voice(6, rate, level: 0.15))
    func effect(_ strength: Double) -> (Double, Double) {
        let y = run(x, rate, config { $0.level = .nr4; $0.nr4Strength = strength }).left
        return (dB(rms(y[Int(2 * rate)..<Int(3.8 * rate)]) / rms(x[Int(2 * rate)..<Int(3.8 * rate)])), dB(rms(y[Int(5 * rate)...]) / rms(x[Int(5 * rate)...])))
    }
    let a = effect(0), b = effect(1)
    check(a.0 < -6 && b.0 < a.0 - 5, String(format: "NR4: szum %.0f dB przy 0%%, %.0f dB przy 100%%", a.0, b.0))
    check(a.1 > -4 && b.1 > -5, String(format: "NR4: głos zostaje (%.1f i %.1f dB)", a.1, b.1))
    for r in [44_100.0, 16_000] {
        let y = run(noise(4, r), r, config { $0.level = .nr4 }).left
        check(y.allSatisfy(\.isFinite) && rms(y[Int(2 * r)...]) < 0.025, "NR4 działa przy \(Int(r)) Hz")
    }
    let all = config {
        $0.level = .nr4; $0.agc = true; $0.snb = true; $0.nb = true; $0.squelch = true; $0.binaural = true; $0.eq = true; $0.band = true
        $0.notches = [1000]; $0.voiceBand = true
    }
    let started = Date(), y = run(x, rate, all), z = run(x, rate, all, block: 333)
    let load = Date().timeIntervalSince(started) / 20
    check(y.stereo && y.left.allSatisfy { $0.isFinite && abs($0) <= 1 } && y.right.allSatisfy(\.isFinite), "wszystkie filtry naraz")
    check(rms(y.left[..<Int(3.5 * rate)]) < 1e-6 && rms(y.left[Int(5 * rate)...]) > 0.01, "wszystkie filtry naraz: szum wyciszony, głos słychać")
    check(rms(z.left[Int(5 * rate)...]) > 0.01, "inna długość bufora")
    check(load < 0.5, String(format: "wszystkie filtry naraz: %.0f%% czasu rzeczywistego", load * 100))
    // włączanie w trakcie pracy
    let d = AudioDenoiser(); var ok = true
    for (i, c) in [config { $0.snb = true }, config { _ in }, config { $0.squelch = true }, config { $0.level = .nr4 }, config { $0.level = .dx; $0.binaural = true }, config { $0.level = .ai; $0.snb = true }].enumerated() {
        d.setConfig(c)
        for _ in 0..<20 { var b = Array(x[(i * 4096)..<(i * 4096 + 1024)]), r = b; _ = d.process(&b, right: &r, count: 1024, sampleRate: rate); ok = ok && b.allSatisfy(\.isFinite) }
        ok = ok && (d.squelchOpen != nil) == c.squelch
    }
    check(ok, "przełączanie filtrów w trakcie odsłuchu")
}
print("  Filtry odsłuchu: \(passed) OK, \(failed) błędów")
exit(failed == 0 ? 0 : 1)
