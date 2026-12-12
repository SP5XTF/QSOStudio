import SwiftUI
import Combine
import CoreGraphics

/// Dane zmieniające się z każdą ramką (linia widma i obraz waterfalla) - w osobnym obiekcie,
/// żeby co ramkę odświeżały się tylko widoki, które je rysują, a nie cały panel z suwakami i siatką.
@MainActor
final class SpectrumFrames: ObservableObject {
    @Published fileprivate(set) var waterfall: CGImage?
    @Published fileprivate(set) var trace: [Float] = []        // 0...1 dla każdej kolumny
    /// Czas dodania każdego wiersza waterfalla (indeks 0 = najnowszy, na górze obrazu) - znaczniki czasu.
    fileprivate(set) var rowTimes: [Date] = []
    /// Liczba wierszy waterfalla (wysokość obrazu) - do położenia znaczników czasu.
    fileprivate(set) var rowCount = 240
    /// Zwiększany przy wyczyszczeniu albo przesunięciu zakresu - peak hold zaczyna od nowa.
    fileprivate(set) var generation = 0
    /// Zakres poziomów linii widma (dB od „tła” do góry) - do skali dB.
    fileprivate(set) var rangeDB: Float = 70
    /// Widok 3D: licznik wyczyszczeń i łączne przesunięcie zakresu (kolumny modelu, dodatnie - w prawo) -
    /// historia 3D przesuwa się razem z waterfallem zamiast zostawiać stare linie w starym miejscu.
    fileprivate(set) var clears = 0
    fileprivate(set) var shiftTotal = 0
    fileprivate(set) var columnCount = 0
}

/// Linia widma i waterfall gotowe do narysowania.
/// Waterfall to bufor pierścieniowy pikseli; najnowszy wiersz jest zawsze na górze obrazu.
@MainActor
final class SpectrumModel: ObservableObject {
    /// Skop RF: natywne 850 punktów radia i dłuższa historia; widmo audio: 640 × 240.
    let columns: Int
    let rows: Int

    /// Dane ramek (obserwowane tylko przez linię widma i waterfall).
    let frames = SpectrumFrames()
    var waterfall: CGImage? { frames.waterfall }
    var trace: [Float] { frames.trace }

    @Published var maxHz: Double = 3000 { didSet { if oldValue != maxHz { clear() } } }
    @Published var floorDB: Float = -110 {                 // poziom „czarnego tła”
        didSet { if !autoFloor, floorDB != oldValue { scheduleRecolor() } }
    }
    @Published var autoFloor = true {                      // tło dopasowywane do poziomu szumu
        didSet { trackedFloor = floorDB; scheduleRecolor() }
    }
    /// Tło liczone przy każdej ramce w trybie Auto. Publikowane do suwaka „Tło” tylko przy zmianie
    /// o co najmniej 1 dB - inaczej cały panel odświeżałby się z każdą ramką.
    private var trackedFloor: Float = -110
    @Published var rangeDB: Float = 70 {                   // kontrast: ile dB od tła do bieli
        didSet { if rangeDB != oldValue { scheduleRecolor() } }
    }
    /// Krzywa jasności waterfalla: < 1 rozjaśnia słabe sygnały, > 1 przyciemnia szum (jak „gamma” w SDR).
    @Published var gamma: Float = 1 {
        didSet { if gamma != oldValue { rebuildCurve(); scheduleRecolor() } }
    }
    @Published var smoothing: Float = 0.6                  // uśrednianie linii widma (0 = brak)
    @Published var rowEvery: Int = 1                       // 1 = najszybszy waterfall
    @Published var paused = false

    /// Historia waterfalla w dB (nie w kolorach) - zmiana tła, kontrastu albo gammy przemalowuje cały obraz,
    /// a nie tylko nowe wiersze. -inf = pusty piksel (czarny).
    private var raw: [Float]
    /// Poziomy 0…255 (kolor nadaje paleta przy tworzeniu obrazu - zmiana palety działa na całą historię).
    private var levels: [UInt8]
    /// Kolory pikseli (z palety) - przeliczane tylko dla nowej linii; całość tylko przy zmianie palety.
    private var pixels: [UInt32]
    private var newestRow = 0
    private var frameCounter = 0
    /// Maksimum z linii pominiętych przy wolnym przesuwie - krótki sygnał nie znika z waterfalla.
    private var rowPeak: [Float] = []
    private var smoothed: [Float] = []
    /// Ostatni wiersz zapisany w waterfallu (dB) - punkt startowy płynnego przejścia do nowej ramki.
    private var lastRow: [Float] = []
    /// Skop RF: maksimum surowych ramek od ostatniego wiersza waterfalla - waterfall bez wygładzania i bez
    /// przejść między ramkami (ostry jak na ekranie radia); „Wygładzanie” działa tylko na linię widma.
    private var rawPeak: [Float] = []
    /// Waterfall między ramkami: przejście od poprzedniej surowej ramki do najnowszej (bez uśredniania w czasie).
    /// Same powtórzenia ostatniej ramki dawały przy wolnym CI-V (kilka ramek na sekundę) wysokie prostokątne bloki.
    private var rawFrom: [Float] = []
    private var rawTo: [Float] = []
    /// Poziom 0…1 -> 0…255 z gammą (tablica, bez pow() dla każdego piksela).
    private var curve: [UInt8] = (0...1023).map { UInt8(Float($0) / 1023 * 255) }
    /// Tło, z którym pomalowano historię (Auto) - przy zmianie trzeba ją przemalować.
    private var paintedFloor: Float = .nan
    private var recolorPending = false
    private var lastRecolor = Date.distantPast
    private var lookup: [UInt32] = WaterfallPalette.classic.lookupTable()
    /// Paleta waterfalla (z zakładki EKRAN); zmiana przemalowuje od razu cały obraz.
    var palette: WaterfallPalette = .classic {
        didSet {
            guard palette != oldValue else { return }
            lookup = palette.lookupTable()
            for i in levels.indices { pixels[i] = lookup[Int(levels[i])] }   // raz, przy zmianie palety
            frames.waterfall = makeImage()
        }
    }
    enum PaletteRole { case rf, audio }
    private var paletteSubscription: AnyCancellable?
    private var speedSubscription: AnyCancellable?
    private let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()

    /// `rows`: wysokość historii (RF: 600 dla skopu Icom odświeżanego z częstotliwością ekranu; 320 - skop FT-710
    /// jak w FT710Control, wiersz na ramkę z FT4222).
    init(role: PaletteRole = .rf, rows rowCount: Int? = nil) {
        columns = role == .rf ? 850 : 640
        rows = rowCount ?? (role == .rf ? 600 : 240)
        raw = [Float](repeating: -.infinity, count: columns * (rowCount ?? (role == .rf ? 600 : 240)))
        levels = [UInt8](repeating: 0, count: columns * (rowCount ?? (role == .rf ? 600 : 240)))
        pixels = [UInt32](repeating: 0xFF00_0000, count: columns * rows)
        frames.rowCount = rows
        frames.waterfall = makeImage()
        // Paleta z ustawień ekranu: skop RF zawsze, widmo audio - gdy włączone „ta sama paleta”.
        let display = DisplaySettings.shared
        paletteSubscription = display.$palette.combineLatest(display.$audioSamePalette)
            .sink { [weak self] palette, same in
                let wanted = (role == .rf || same) ? palette : .classic
                // poza bieżącą aktualizacją widoku (zmiana palety publikuje nowy obraz waterfalla)
                DispatchQueue.main.async { if self?.palette != wanted { self?.palette = wanted } }
            }
        if role == .rf {
            // tylko faktyczna zmiana, i nie w trakcie budowania widoku (subskrypcja startuje przy tworzeniu skopu)
            speedSubscription = display.$speed.removeDuplicates().sink { [weak self] speed in
                DispatchQueue.main.async { if self?.rowEvery != speed { self?.rowEvery = speed } }
            }
        }
    }

    func clear() {
        for i in raw.indices { raw[i] = -.infinity }
        for i in levels.indices { levels[i] = 0 }
        let black = lookup[0]
        for i in pixels.indices { pixels[i] = black }
        smoothed = []
        lastRow = []
        rawPeak = []
        rawFrom = []
        rawTo = []
        tweenFrom = []
        tweenTo = []
        shown = []
        frames.trace = []
        frameCounter = 0
        rowPeak = []
        frames.rowTimes = []
        frames.generation += 1
        frames.clears += 1
        frames.waterfall = makeImage()
    }

    /// Przesunięcie zakresu (strojenie w trybie CENTER) - stare szczyty peak hold nie pasują do nowej osi.
    func rangeShifted() {
        frames.generation += 1
    }

    /// Strojenie w trybie CENTER: cała historia waterfalla przesuwa się o `n` kolumn (dodatnie - w prawo), tak jak
    /// na ekranie radia - sygnały zostają na swoich częstotliwościach zamiast „skakać” razem ze środkiem skopu.
    /// Odsłonięty brzeg jest czarny. Linia widma (uśrednianie) i szczyty zaczynają od nowej ramki.
    func shift(columns n: Int) {
        guard n != 0 else { return }
        guard abs(n) < columns else { clear(); return }
        let width = columns, count = abs(n)
        raw.withUnsafeMutableBufferPointer { buffer in
            guard let base = buffer.baseAddress else { return }
            for row in 0..<rows {
                let start = base + row * width
                let bytes = (width - count) * MemoryLayout<Float>.stride
                if n > 0 {
                    memmove(start + count, start, bytes)
                    for i in 0..<count { start[i] = -.infinity }
                } else {
                    memmove(start, start + count, bytes)
                    for i in (width - count)..<width { start[i] = -.infinity }
                }
            }
        }
        levels.withUnsafeMutableBufferPointer { buffer in
            guard let base = buffer.baseAddress else { return }
            for row in 0..<rows {
                let start = base + row * width
                if n > 0 {
                    memmove(start + count, start, width - count)
                    memset(start, 0, count)
                } else {
                    memmove(start, start + count, width - count)
                    memset(start + (width - count), 0, count)
                }
            }
        }
        for i in levels.indices { pixels[i] = lookup[Int(levels[i])] }
        smoothed = []
        lastRow = []
        rawPeak = []
        rawFrom = []
        rawTo = []
        tweenFrom = []
        tweenTo = []
        shown = []
        rowPeak = []
        frames.generation += 1
        frames.columnCount = columns
        frames.shiftTotal += n
        frames.waterfall = makeImage()
    }

    /// Nowa ramka FFT: dBFS dla binów 0..<N/2.
    func ingest(db: [Float], sampleRate: Double) {
        guard !paused, db.count > 1, sampleRate > 0 else { return }

        let binHz = sampleRate / Double(db.count * 2)
        let columnHz = maxHz / Double(columns)
        let lastBin = db.count - 1

        // Kolumna = maksimum z binów, które obejmuje (żeby wąskie sygnały CW nie znikały).
        var line = [Float](repeating: floorDB, count: columns)
        for c in 0..<columns {
            let lo = max(1, Int(Double(c) * columnHz / binHz))
            let hi = min(lastBin, max(lo, Int(Double(c + 1) * columnHz / binHz)))
            guard lo <= hi else { continue }
            var peak = db[lo]
            if hi > lo {
                for b in (lo + 1)...hi where db[b] > peak { peak = db[b] }
            }
            line[c] = peak
        }

        commit(line)
    }

    /// Linia widma już w dB na równej siatce częstotliwości (np. skop RF radia: IC-7300 - 475 punktów,
    /// FT-710 - 850). Więcej punktów niż kolumn: kolumna bierze maksimum (wąskie sygnały nie giną);
    /// mniej: interpolacja liniowa (gładka linia zamiast schodków).
    func ingest(line source: [Float]) {
        RenderStats.tick("ramki")
        guard !paused, !source.isEmpty else { return }
        commit(resample(source))
    }

    private func commit(_ line: [Float]) {
        if autoFloor { trackNoiseFloor(line) }

        if smoothed.count != columns { smoothed = line }
        let a = min(max(smoothing, 0), 0.95)
        for c in 0..<columns {
            smoothed[c] = a * smoothed[c] + (1 - a) * line[c]
        }
        frames.rangeDB = max(rangeDB, 1)
        frames.trace = smoothed.map(normalize)

        // waterfall z surowej linii (jak w FT710Control) - maksimum z ramek składających się na wiersz
        if rowPeak.count != columns { rowPeak = line } else {
            for c in 0..<columns { rowPeak[c] = max(rowPeak[c], line[c]) }
        }
        frameCounter += 1
        guard frameCounter % max(1, rowEvery) == 0 else { return }

        // tło/kontrast/gamma zmienione (suwak albo Auto) - cała historia w nowych kolorach
        if recolorPending || needsRecolorForFloor { recolorAll() }

        writeRow(rowPeak, at: Date())
        rowPeak = []                                   // od nowa dla kolejnej linii waterfalla
        frames.waterfall = makeImage()
    }

    /// Nowy wiersz waterfalla (dB) na górze obrazu.
    private func writeRow(_ line: [Float], at time: Date) {
        newestRow = (newestRow - 1 + rows) % rows
        let n = columns
        let base = newestRow * n
        // ustawienia (@Published) odczytane raz na wiersz - wcześniej dla każdego piksela (850 × kilka odczytów
        // przez Combine na wiersz), co przy ramkach FT-710 zjadało główny wątek
        let floor = effectiveFloor, range = max(rangeDB, 1)
        let curve = self.curve, lookup = self.lookup
        for c in 0..<min(n, line.count) {
            let value = line[c]
            raw[base + c] = value
            let shade: UInt8 = value.isFinite ? curve[Int(min(max((value - floor) / range, 0), 1) * 1023)] : 0
            levels[base + c] = shade
            pixels[base + c] = lookup[Int(shade)]
        }
        frames.rowTimes.insert(time, at: 0)            // czas wiersza - znaczniki czasu na waterfallu
        if frames.rowTimes.count > rows { frames.rowTimes.removeLast(frames.rowTimes.count - rows) }
    }

    // MARK: Skop RF - obraz odświeżany z częstotliwością ekranu

    /// Ramki z radia przychodzą kilkanaście razy na sekundę i nierówno. Ekran nie czeka na nie: co klatkę
    /// (60 Hz, `renderTick`) linia widma przechodzi płynnie od poprzedniego stanu do najnowszej ramki,
    /// a waterfall przesuwa się o stałą liczbę wierszy - jak na ekranie radia albo w SDR. Dzięki temu
    /// ani szczyty, ani waterfall nie „klatkują”, a wygładzanie nie musi być duże.
    private var tweenFrom: [Float] = []
    private var tweenTo: [Float] = []
    private var tweenStart = Date.distantPast
    private var frameInterval: TimeInterval = 0.08
    private var lastFrameTime = Date.distantPast
    private var shown: [Float] = []
    private var rowCredit = 0.0

    /// Nowa ramka z radia (dB, dowolna liczba punktów) - cel, do którego płynie obraz.
    func receive(line source: [Float]) {
        RenderStats.tick("ramki")
        guard !paused, !source.isEmpty else { return }
        let line = resample(source)
        if autoFloor { trackNoiseFloor(line) }
        let now = Date()
        let dt = now.timeIntervalSince(lastFrameTime)
        lastFrameTime = now
        if dt < 1 { frameInterval = frameInterval * 0.85 + min(max(dt, 0.01), 0.5) * 0.15 }

        if smoothed.count != columns { smoothed = line }
        let a = min(max(smoothing, 0), 0.95)
        for c in 0..<columns { smoothed[c] = a * smoothed[c] + (1 - a) * line[c] }
        // waterfall: punkty radia bez interpolacji (każdy punkt to ostry pasek, jak na ekranie radia)
        let sharp = source.count < columns ? resampleNearest(source) : line
        rawFrom = lastRow.count == columns ? lastRow : sharp   // od wiersza, który jest teraz na górze waterfalla
        rawTo = sharp

        tweenFrom = shown.count == columns ? shown : smoothed   // od tego, co jest teraz na ekranie
        tweenTo = smoothed
        tweenStart = now
    }

    /// Jedna klatka ekranu: linia widma w pół drogi między ramkami, `rowsPerSecond` wierszy waterfalla na sekundę.
    func renderTick(rowsPerSecond: Double, elapsed: TimeInterval) {
        guard !paused, tweenTo.count == columns else { return }
        let t = Float(min(max(Date().timeIntervalSince(tweenStart) / max(frameInterval, 0.016), 0), 1))
        if shown.count != columns { shown = tweenTo }
        if tweenFrom.count == columns {
            for c in 0..<columns { shown[c] = tweenFrom[c] + (tweenTo[c] - tweenFrom[c]) * t }
        }
        frames.rangeDB = max(rangeDB, 1)
        frames.trace = shown.map(normalize)

        rowCredit += rowsPerSecond * elapsed
        let count = min(Int(rowCredit), 8)
        guard count > 0 else { return }
        rowCredit -= Double(count)
        if recolorPending || needsRecolorForFloor { recolorAll() }
        let now = Date()
        // wiersze z surowych ramek (bez wygładzania w czasie): w pół drogi między poprzednią a najnowszą ramką,
        // a po dojściu do niej - najnowsza ramka; brak ramek - powtórzenie ostatniego wiersza
        var row = lastRow.count == columns ? lastRow : shown
        if rawTo.count == columns {
            let target = Float(min(max(now.timeIntervalSince(tweenStart) / max(frameInterval, 0.016), 0), 1))
            let from = rawFrom.count == columns ? rawFrom : rawTo
            let start = row
            for k in 1...count {
                let f = Float(k) / Float(count)
                let t = target                                 // pozycja między ramkami w tej klatce
                var next = [Float](repeating: 0, count: columns)
                for c in 0..<columns {
                    let goal = from[c] + (rawTo[c] - from[c]) * t
                    next[c] = start[c] + (goal - start[c]) * f
                }
                writeRow(next, at: now)
                row = next
            }
        } else {
            for _ in 1...count { writeRow(row, at: now) }
        }
        lastRow = row
        frames.waterfall = makeImage()
    }

    /// Mniej punktów niż kolumn: każda kolumna bierze najbliższy punkt (bez rozmywania sąsiednich).
    private func resampleNearest(_ source: [Float]) -> [Float] {
        let last = source.count - 1
        let scale = Double(source.count) / Double(columns)
        return (0..<columns).map { source[min(Int(Double($0) * scale), last)] }
    }

    /// Punkty radia na kolumny: więcej punktów - maksimum (wąskie sygnały nie giną), mniej - interpolacja.
    private func resample(_ source: [Float]) -> [Float] {
        var line = [Float](repeating: floorDB, count: columns)
        if source.count < columns {
            let last = source.count - 1
            let scale = Double(last) / Double(max(columns - 1, 1))
            for c in 0..<columns {
                let x = Double(c) * scale
                let i = min(Int(x), last)
                let j = min(i + 1, last)
                let f = Float(x - Double(i))
                line[c] = source[i] + (source[j] - source[i]) * f
            }
        } else {
            let ratio = Double(source.count) / Double(columns)
            for c in 0..<columns {
                let lo = min(Int(Double(c) * ratio), source.count - 1)
                let hi = min(max(lo, Int(Double(c + 1) * ratio) - 1), source.count - 1)
                var peak = source[lo]
                if hi > lo {
                    for i in (lo + 1)...hi where source[i] > peak { peak = source[i] }
                }
                line[c] = peak
            }
        }
        return line
    }

    // MARK: Kolory waterfalla

    /// Poziom 0…255 dla wartości w dB (tło, zakres, gamma).
    private func level(for value: Float) -> UInt8 {
        guard value.isFinite else { return 0 }
        return curve[Int(normalize(value) * 1023)]
    }

    private func rebuildCurve() {
        let g = min(max(gamma, 0.3), 3)
        curve = (0...1023).map { UInt8((pow(Float($0) / 1023, g) * 255).rounded()) }
    }

    /// Auto tło przesuwa się powoli - historia przemalowywana co najwyżej 4 razy na sekundę i dopiero przy
    /// różnicy co najmniej 0,5 dB, żeby nie liczyć całego obrazu z każdą ramką.
    private var needsRecolorForFloor: Bool {
        guard autoFloor else { return false }
        guard paintedFloor.isFinite else { return true }
        return abs(effectiveFloor - paintedFloor) >= 0.5 && Date().timeIntervalSince(lastRecolor) > 0.25
    }

    /// Zmiana z suwaka: przemalowanie przy najbliższej ramce, a gdy ramki nie przychodzą (pauza,
    /// brak sygnału) - zaraz po zmianie.
    private func scheduleRecolor() {
        guard !recolorPending else { return }
        recolorPending = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { [weak self] in
            guard let self, self.recolorPending else { return }
            self.recolorAll()
            self.frames.trace = self.smoothed.map(self.normalize)
            self.frames.waterfall = self.makeImage()
        }
    }

    private func recolorAll() {
        recolorPending = false
        lastRecolor = Date()
        paintedFloor = effectiveFloor
        let floor = effectiveFloor, range = max(rangeDB, 1)
        raw.withUnsafeBufferPointer { values in
            levels.withUnsafeMutableBufferPointer { lv in
                pixels.withUnsafeMutableBufferPointer { px in
                    for i in 0..<values.count {
                        let v = values[i]
                        var level: UInt8 = 0
                        if v.isFinite {
                            let t = min(max((v - floor) / range, 0), 1)
                            level = curve[Int(t * 1023)]
                        }
                        lv[i] = level
                        px[i] = lookup[Int(level)]
                    }
                }
            }
        }
    }

    /// Szum pasma ma wypadać ciemnoniebiesko (ok. 25% skali), żeby sygnały miały zapas jasności.
    /// Poziom szumu = 40. percentyl kolumn: odporny na pojedyncze silne sygnały
    /// i na pasmo zaporowe filtra radia (część widma powyżej szerokości filtra).
    private func trackNoiseFloor(_ line: [Float]) {
        let sorted = line.sorted()
        let noise = sorted[Int(Double(sorted.count - 1) * 0.4)]
        let target = noise - 0.25 * max(rangeDB, 1)
        let error = target - trackedFloor
        // duży błąd (start, zmiana głośności w radiu) - skok; mały - powolne dociąganie
        trackedFloor = abs(error) > 15 ? target : trackedFloor + 0.05 * error
        if abs(trackedFloor - floorDB) >= 1 { floorDB = trackedFloor }
    }

    /// Tło użyte do rysowania: w trybie Auto liczone na bieżąco, w ręcznym - z suwaka.
    private var effectiveFloor: Float { autoFloor ? trackedFloor : floorDB }

    private func normalize(_ value: Float) -> Float {
        min(max((value - effectiveFloor) / max(rangeDB, 1), 0), 1)
    }

    private func makeImage() -> CGImage? {
        // Najnowszy wiersz na górze; kolory z tablicy palety.
        // Najnowszy wiersz na górze: dwa bloki pamięci, bez pętli po pikselach (główny wątek, 27 kl./s).
        let split = newestRow * columns
        var ordered = [UInt32]()
        ordered.reserveCapacity(pixels.count)
        ordered.append(contentsOf: pixels[split...])
        ordered.append(contentsOf: pixels[..<split])

        let data = ordered.withUnsafeBytes { Data($0) }
        guard let provider = CGDataProvider(data: data as CFData) else { return nil }
        // Piksel = 0xAARRGGBB w słowie 32-bit little-endian.
        let info = CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipFirst.rawValue
                                    | CGBitmapInfo.byteOrder32Little.rawValue)
        return CGImage(width: columns, height: rows,
                       bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: columns * 4,
                       space: colorSpace, bitmapInfo: info, provider: provider,
                       decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    }

}
