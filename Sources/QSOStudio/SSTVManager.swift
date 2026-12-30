import Foundation
import AppKit
import AVFoundation
import ImageIO
import UniformTypeIdentifiers

/// SSTV: odbiór (dekoder na dźwięku z radia), galeria odebranych obrazów, przygotowanie i nadawanie obrazu.
@MainActor
final class SSTVManager: ObservableObject {
    // MARK: Odbiór
    @Published var rxEnabled: Bool {
        didSet {
            UserDefaults.standard.set(rxEnabled, forKey: "sstvRX")
            decoder.setPaused(!rxEnabled)
            updateTap()
            if !rxEnabled { receiving = false; rxStatus = L("Odbiór SSTV wyłączony") }
            else { rxStatus = L("Czekam na nagłówek VIS…") }
        }
    }
    @Published var autoSave: Bool { didSet { UserDefaults.standard.set(autoSave, forKey: "sstvAutoSave") } }
    @Published private(set) var rxImage: CGImage?
    @Published private(set) var rxMode: SSTVMode?
    @Published private(set) var rxProgress = 0.0
    @Published private(set) var rxStatus = L("Czekam na nagłówek VIS…")
    @Published private(set) var receiving = false
    @Published private(set) var tone: Float = 0
    @Published private(set) var gallery: [URL] = []

    // MARK: Nadawanie
    @Published var txVIS: Int { didSet { UserDefaults.standard.set(txVIS, forKey: "sstvTXMode"); rebuildPreview() } }
    @Published var overlayText: String { didSet { UserDefaults.standard.set(overlayText, forKey: "sstvOverlay"); rebuildPreview() } }
    @Published var overlayCall: Bool { didSet { UserDefaults.standard.set(overlayCall, forKey: "sstvOverlayCall"); rebuildPreview() } }
    /// Położenie, wielkość i kolory napisów; odpowiedź ma własny układ.
    @Published var overlayLayout: SSTVOverlayLayout {
        didSet {
            guard overlayLayout != oldValue else { return }
            // zmiana trybu (zwykły / odpowiedź) tylko wczytuje układ
            if overlayLayout.isReply == oldValue.isReply {
                UserDefaults.standard.set(overlayLayout.data, forKey: Self.layoutKey(isReply: overlayLayout.isReply))
            }
            rebuildPreview()
        }
    }
    /// Miejsce napisów i miniaturki na obrazie, w pikselach od lewego górnego rogu.
    @Published private(set) var overlayFrames: [SSTVOverlayElement: CGRect] = [:]
    /// Odebrany obraz, na który odpowiadamy; nil - zwykłe nadawanie.
    @Published private(set) var replyImage: CGImage?
    @Published var replyCall = "" { didSet { if replyCall != oldValue { rebuildPreview() } } }
    @Published var replyReport = SSTVManager.defaultReport { didSet { if replyReport != oldValue { rebuildPreview() } } }
    @Published var replyText = "" { didSet { if replyText != oldValue { rebuildPreview() } } }
    @Published var txLevel: Double { didSet { UserDefaults.standard.set(txLevel, forKey: "sstvLevel"); output.level = txLevel } }
    @Published private(set) var txPreview: CGImage?
    @Published private(set) var transmitting = false { didSet { if transmitting != oldValue { AppLog.info("SSTV", transmitting ? "nadawanie" : "koniec nadawania") } } }
    @Published private(set) var txProgress = 0.0
    @Published private(set) var txMessage: String?
    @Published private(set) var txOK = false

    var txMode: SSTVMode { SSTVMode.byVIS(txVIS) ?? SSTVMode.all[0] }

    static let folder: URL = {
        let pictures = FileManager.default.urls(for: .picturesDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser
        return pictures.appendingPathComponent("QSO Studio SSTV", isDirectory: true)
    }()

    private let decoder = SSTVDecoder()
    private weak var cat: CATClient?
    private weak var audio: AudioManager?
    private var callsign: () -> String = { "" }
    private var txSource: CGImage? { didSet { background = nil } }
    /// Obraz do nadania przeskalowany do trybu, bez napisów - żeby przesuwanie napisu nie skalowało zdjęcia od nowa.
    private var background: (vis: Int, image: CGImage)?
    /// Znak i raport z panelu dziennika obok (wpisywane do odpowiedzi).
    private var logCall = ""
    private var logReport = ""
    private static let defaultReport = "595"
    private static func layoutKey(isReply: Bool) -> String { isReply ? "sstvReplyLayout" : "sstvLayout" }
    private var txFrame: [UInt8] = []
    /// Dźwięk do radia: poziom TX na żywo, wznowienie po zatrzymaniu silnika audio.
    private let output = TXAudioPlayer(module: "SSTV")
    private var txStarted = Date()
    private var txDuration = 0.0
    private var progressTimer: Timer?
    /// Numer nadawania - spóźniony koniec poprzedniego nie przerywa następnego.
    private var txSerial = 0

    init() {
        let d = UserDefaults.standard
        rxEnabled = d.object(forKey: "sstvRX") as? Bool ?? true
        autoSave = d.object(forKey: "sstvAutoSave") as? Bool ?? true
        txVIS = d.object(forKey: "sstvTXMode") as? Int ?? 44
        overlayText = d.string(forKey: "sstvOverlay") ?? ""
        overlayCall = d.object(forKey: "sstvOverlayCall") as? Bool ?? true
        overlayLayout = SSTVOverlayLayout(isReply: false, data: d.data(forKey: Self.layoutKey(isReply: false)))
        txLevel = d.object(forKey: "sstvLevel") as? Double ?? 0.6
    }

    func attach(audio: AudioManager, cat: CATClient, callsign: @escaping () -> String) {
        guard self.audio == nil else { return }
        self.audio = audio
        self.cat = cat
        self.callsign = callsign
        decoder.setPaused(!rxEnabled)
        decoder.onEvent = { [weak self] event in
            Task { @MainActor in self?.handle(event) }
        }
        updateTap()
        loadGallery()
        if txSource == nil { useTestPattern() }
    }

    // MARK: - Odbiór

    /// Wyłączony odbiór - dekoder w ogóle nie dostaje dźwięku.
    private func updateTap() {
        guard let audio else { return }
        if rxEnabled {
            audio.sampleTap.set("sstv") { [decoder] samples, rate in decoder.append(samples, sampleRate: rate) }
        } else {
            audio.sampleTap.set("sstv", nil)
        }
    }

    private func handle(_ event: SSTVDecoder.Event) {
        switch event {
        case .started(let mode):
            receiving = true
            rxMode = mode
            rxProgress = 0
            rxStatus = L("Odbiór: {1}", mode.name)
        case .progress(let image, let progress):
            rxImage = image
            rxProgress = progress
        case .finished(let image, let mode, let complete):
            rxImage = image
            receiving = false
            rxProgress = complete ? 1 : rxProgress
            rxStatus = complete ? L("Odebrano: {1}", mode.name) : L("Odebrano część obrazu: {1} (sygnał zanikł)", mode.name)
            if autoSave { save(image, mode: mode) }
        case .tone(let hz):
            if abs(hz - tone) > 5 { tone = hz }
        }
    }

    func stopReception() { decoder.stopReception() }

    func saveCurrent() {
        guard let rxImage, let rxMode else { return }
        save(rxImage, mode: rxMode)
    }

    private func save(_ image: CGImage, mode: SSTVMode) {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyy-MM-dd_HHmmss"
        var name = formatter.string(from: Date()) + "UTC_" + mode.name.replacingOccurrences(of: " ", with: "")
        if let hz = cat?.freqA, hz > 0 { name += String(format: "_%.3fMHz", Double(hz) / 1_000_000) }
        let url = Self.folder.appendingPathComponent(name + ".png")
        do {
            try FileManager.default.createDirectory(at: Self.folder, withIntermediateDirectories: true)
            guard let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
                throw CocoaError(.fileWriteUnknown)
            }
            CGImageDestinationAddImage(destination, image, nil)
            guard CGImageDestinationFinalize(destination) else { throw CocoaError(.fileWriteUnknown) }
            rxStatus += " · " + L("zapisano {1}", url.lastPathComponent)
            loadGallery()
        } catch {
            rxStatus += " · " + L("nie udało się zapisać: {1}", error.localizedDescription)
        }
    }

    func loadGallery() {
        let files = (try? FileManager.default.contentsOfDirectory(at: Self.folder, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
        let images = SSTVGalleryItem.newestFirst(files)
        if images != gallery { gallery = images }
    }

    func openGalleryFolder() {
        try? FileManager.default.createDirectory(at: Self.folder, withIntermediateDirectories: true)
        NSWorkspace.shared.open(Self.folder)
    }

    // MARK: - Obraz do nadania

    func chooseImage() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url,
              let image = NSImage(contentsOf: url),
              let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return }
        txSource = cg
        rebuildPreview()
    }

    /// Plansza testowa: pasy kolorów, gradient, znak.
    func useTestPattern() {
        let w = 640, h = 496
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
        let bars: [(CGFloat, CGFloat, CGFloat)] = [(1, 1, 1), (1, 1, 0), (0, 1, 1), (0, 1, 0), (1, 0, 1), (1, 0, 0), (0, 0, 1), (0, 0, 0)]
        for (i, c) in bars.enumerated() {
            ctx.setFillColor(red: c.0, green: c.1, blue: c.2, alpha: 1)
            ctx.fill(CGRect(x: CGFloat(i) * CGFloat(w) / 8, y: CGFloat(h) / 2, width: CGFloat(w) / 8 + 1, height: CGFloat(h) / 2))
        }
        let colors = [CGColor(red: 0, green: 0.2, blue: 0.6, alpha: 1), CGColor(red: 0.9, green: 0.4, blue: 0, alpha: 1)] as CFArray
        if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
            ctx.saveGState()
            ctx.clip(to: CGRect(x: 0, y: 0, width: CGFloat(w), height: CGFloat(h) / 2))   // tylko dolna połowa
            ctx.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: w, y: 0), options: [])
            ctx.restoreGState()
        }
        ctx.setFillColor(gray: 1, alpha: 1)
        ctx.fill(CGRect(x: 0, y: CGFloat(h) / 2 - 6, width: CGFloat(w), height: 6))
        txSource = ctx.makeImage()
        rebuildPreview()
    }

    // MARK: - Odpowiedź

    /// Odpowiedź na odebrany obraz: jego miniaturka, znak korespondenta i raport na obrazie do nadania.
    func reply(to image: CGImage) {
        replyCall = logCall
        replyReport = logReport.isEmpty ? Self.defaultReport : logReport
        replyText = ""
        replyImage = image
        overlayLayout = SSTVOverlayLayout(isReply: true, data: UserDefaults.standard.data(forKey: Self.layoutKey(isReply: true)))
        rebuildPreview()
    }

    func replyToReceived() {
        guard let rxImage, !receiving else { return }
        reply(to: rxImage)
    }

    func reply(toFile url: URL) {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            txOK = false
            txMessage = L("Nie udało się wczytać obrazu {1}", url.lastPathComponent)
            return
        }
        reply(to: image)
    }

    func endReply() {
        guard replyImage != nil else { return }
        replyImage = nil
        overlayLayout = SSTVOverlayLayout(isReply: false, data: UserDefaults.standard.data(forKey: Self.layoutKey(isReply: false)))
        rebuildPreview()
    }

    /// Znak i raport wpisane w dzienniku obok trafiają do odpowiedzi; wyczyszczenie dziennika jej nie zmienia.
    func logChanged(call: String, report: String) {
        logCall = call
        logReport = report
        guard replyImage != nil else { return }
        if !call.isEmpty { replyCall = call }
        if !report.isEmpty { replyReport = report }
    }

    // MARK: - Napisy na obrazie

    /// Elementy widoczne na obrazie, w kolejności rysowania.
    var overlayElements: [SSTVOverlayElement] {
        SSTVOverlayElement.allCases.filter { $0 == .thumbnail ? replyImage != nil : !overlayString($0).isEmpty }
    }

    private func overlayString(_ element: SSTVOverlayElement) -> String {
        switch element {
        case .thumbnail: return ""
        case .call: return overlayCall ? callsign().uppercased() : ""
        case .text: return replyImage == nil ? overlayText : replyText
        case .report: return replyImage == nil ? "" : SSTVOverlayGeometry.reportText(call: replyCall, report: replyReport)
        }
    }

    /// Przesuwa element tak, żeby jego lewy górny róg był w danym punkcie obrazu.
    func moveOverlay(_ element: SSTVOverlayElement, to origin: CGPoint) {
        guard let frame = overlayFrames[element] else { return }
        var style = overlayLayout[element]
        let canvas = CGSize(width: txMode.width, height: txMode.height)
        (style.x, style.y) = SSTVOverlayGeometry.position(origin: origin, size: frame.size, in: canvas, current: style)
        overlayLayout[element] = style
    }

    func resetOverlay() { overlayLayout = SSTVOverlayLayout(isReply: overlayLayout.isReply) }

    /// Obraz do nadania w rozdzielczości trybu (wypełnienie z przycięciem), bez napisów.
    private func scaledBackground(_ source: CGImage, mode: SSTVMode) -> CGImage? {
        if let background, background.vis == mode.vis { return background.image }
        let w = CGFloat(mode.width), h = CGFloat(mode.height)
        guard let ctx = Self.context(mode) else { return nil }
        ctx.setFillColor(gray: 0, alpha: 1)
        ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
        let scale = max(w / CGFloat(source.width), h / CGFloat(source.height))
        let drawW = CGFloat(source.width) * scale, drawH = CGFloat(source.height) * scale
        ctx.interpolationQuality = .high
        ctx.draw(source, in: CGRect(x: (w - drawW) / 2, y: (h - drawH) / 2, width: drawW, height: drawH))
        guard let image = ctx.makeImage() else { return nil }
        background = (mode.vis, image)
        return image
    }

    private static func context(_ mode: SSTVMode) -> CGContext? {
        CGContext(data: nil, width: mode.width, height: mode.height, bitsPerComponent: 8, bytesPerRow: mode.width * 4,
                  space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
    }

    /// Obraz w rozdzielczości trybu z nakładką: napisy, a w odpowiedzi także miniaturka odebranego obrazu.
    func rebuildPreview() {
        guard let source = txSource else { txPreview = nil; return }
        let mode = txMode
        let w = mode.width, h = mode.height
        guard let base = scaledBackground(source, mode: mode), let ctx = Self.context(mode) else { return }
        ctx.draw(base, in: CGRect(x: 0, y: 0, width: w, height: h))

        let canvas = CGSize(width: w, height: h)
        var frames: [SSTVOverlayElement: CGRect] = [:]
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
        for element in overlayElements {
            let style = overlayLayout[element]
            if element == .thumbnail {
                if let replyImage { frames[element] = Self.drawThumbnail(replyImage, style: style, in: ctx, canvas: canvas) }
            } else {
                frames[element] = Self.drawText(overlayString(element), style: style, canvas: canvas)
            }
        }
        NSGraphicsContext.restoreGraphicsState()
        overlayFrames = frames

        guard let image = ctx.makeImage(), let data = ctx.data else { return }
        let bytes = data.bindMemory(to: UInt8.self, capacity: w * h * 4)
        var rgb = [UInt8](repeating: 0, count: w * h * 3)
        for i in 0..<(w * h) {
            rgb[i * 3] = bytes[i * 4]; rgb[i * 3 + 1] = bytes[i * 4 + 1]; rgb[i * 3 + 2] = bytes[i * 4 + 2]
        }
        txFrame = rgb
        txPreview = image
    }

    /// Prostokąt od lewego górnego rogu na układ CoreGraphics (początek w lewym dolnym).
    private static func flipped(_ frame: CGRect, _ canvas: CGSize) -> CGRect {
        CGRect(x: frame.minX, y: canvas.height - frame.maxY, width: frame.width, height: frame.height)
    }

    private static func drawThumbnail(_ image: CGImage, style: SSTVOverlayStyle, in ctx: CGContext, canvas: CGSize) -> CGRect {
        let width = canvas.width * CGFloat(style.size)
        var size = CGSize(width: width, height: width * CGFloat(image.height) / CGFloat(max(image.width, 1)))
        let fit = SSTVOverlayGeometry.fit(size, in: canvas)
        size = CGSize(width: (size.width * fit).rounded(), height: (size.height * fit).rounded())
        let frame = SSTVOverlayGeometry.frame(size, style: style, in: canvas)
        let rect = flipped(frame, canvas).integral
        let border = max(1, (canvas.width / 160).rounded())
        ctx.setFillColor(style.nsColor.cgColor)
        ctx.fill(rect)
        ctx.interpolationQuality = .high
        ctx.draw(image, in: rect.insetBy(dx: border, dy: border))
        return frame
    }

    private static func drawText(_ text: String, style: SSTVOverlayStyle, canvas: CGSize) -> CGRect {
        let shadow = NSShadow()
        shadow.shadowColor = style.needsLightShadow ? NSColor.white : NSColor.black
        shadow.shadowBlurRadius = 3
        shadow.shadowOffset = NSSize(width: 1, height: -1)
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = style.x > 0.66 ? .right : style.x < 0.34 ? .left : .center
        func string(_ fontSize: CGFloat) -> NSAttributedString {
            NSAttributedString(string: text, attributes: [
                .font: NSFont.boldSystemFont(ofSize: fontSize), .foregroundColor: style.nsColor,
                .shadow: shadow, .paragraphStyle: paragraph])
        }
        // za długi napis jest zmniejszany, a nie obcinany
        let wanted = canvas.height * style.size
        let fit = SSTVOverlayGeometry.fit(string(wanted).size(), in: canvas)
        let shown = string(fit < 1 ? wanted * fit * 0.98 : wanted)
        let measured = shown.size()
        let size = CGSize(width: ceil(measured.width) + 1, height: ceil(measured.height))
        let frame = SSTVOverlayGeometry.frame(size, style: style, in: canvas)
        shown.draw(with: flipped(frame, canvas), options: [.usesLineFragmentOrigin])
        return frame
    }

    /// Obraz odebrany - jako źródło do odesłania (np. z nakładką „Twój obraz, 595”).
    func useReceivedAsSource() {
        guard let rxImage else { return }
        txSource = rxImage
        rebuildPreview()
    }

    // MARK: - Nadawanie

    func transmit(armed: Bool) {
        guard let cat, let audio else { return }
        txMessage = nil
        txOK = false
        guard armed, cat.isConnected else {
            txMessage = L("Nadawanie wymaga połączenia z radiem i zaznaczenia „Odblokuj TX”.")
            return
        }
        guard audio.radioOut != 0 else {
            txMessage = L("Wybierz w zakładce AUDIO urządzenie „Do radia (TX)”.")
            return
        }
        let mode = txMode
        guard mode.duration + 2 <= cat.txTimeout else {
            txMessage = L("{1} trwa {2} s, a limit nadawania to {3} s - zwiększ limit w bloku TX.",
                          mode.name, Int(mode.duration.rounded()), Int(cat.txTimeout))
            return
        }
        if txFrame.count != mode.width * mode.height * 3 { rebuildPreview() }
        guard txFrame.count == mode.width * mode.height * 3 else { return }

        let rate = 48_000.0
        let samples = SSTVEncoder.encode(rgb: txFrame, mode: mode, sampleRate: rate, amplitude: 1)
        do {
            output.level = txLevel
            try output.prepare(samples: samples, rate: rate, device: audio.radioOut)
        } catch {
            txMessage = L("Audio TX: {1}", error.localizedDescription)
            return
        }
        decoder.setPaused(true)                       // nie dekodujemy własnego nadawania
        transmitting = true
        txProgress = 0
        txDuration = Double(samples.count) / rate
        AppLog.info("SSTV", String(format: "%@, %.1f s, %.3f MHz, radio w trybie %@, poziom TX %.1f dB, wyjście: %@", mode.name, txDuration,
                                   Double(cat.activeFreq) / 1_000_000, cat.modeName, 20 * log10(max(txLevel, 0.001)), audio.radioOutName))
        txSerial += 1
        let serial = txSerial
        output.onFinished = { [weak self] interruptions in
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 200_000_000)
                guard let self, self.txSerial == serial else { return }
                self.finishTX(message: interruptions == 0
                    ? L("Wysłano obraz {1}", mode.name)
                    : L("Wysłano obraz {1}, ale dźwięk do radia przerwał się po drodze ({2}×) - obraz może mieć uszkodzone linie.",
                        mode.name, interruptions), ok: interruptions == 0)
            }
        }
        output.onLost = { [weak self] in
            self?.finishTX(message: L("Nadawanie przerwane - dźwięk do radia się zatrzymał i nie dało się go wznowić. Sprawdź urządzenie „Do radia (TX)” w zakładce AUDIO."))
        }
        cat.ptt(true)
        // chwila na przełączenie radia na nadawanie, potem obraz
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
            guard let self, self.transmitting, self.txSerial == serial else { return }
            self.output.play()
            self.txStarted = Date()
            self.progressTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
                Task { @MainActor in self?.tickTX() }
            }
        }
    }

    private func tickTX() {
        guard transmitting else { return }
        output.check()                                // przerwany dźwięk: wznowienie albo koniec nadawania
        guard transmitting else { return }
        let elapsed = Date().timeIntervalSince(txStarted)
        txProgress = min(elapsed / max(txDuration, 1), 1)
        // radio przestało nadawać (limit czasu, rozłączenie) - nie gramy dalej w próżnię
        if elapsed > 2, let cat, !cat.transmitting || !cat.isConnected {
            finishTX(message: L("Nadawanie przerwane - radio nie nadaje (limit czasu albo rozłączenie)."))
        }
    }

    func stopTX() {
        finishTX(message: L("Nadawanie zatrzymane."))
    }

    private func finishTX(message: String, ok: Bool = false) {
        guard transmitting else { return }
        txOK = ok
        transmitting = false
        progressTimer?.invalidate()
        progressTimer = nil
        output.stop()
        cat?.ptt(false)
        txMessage = message
        txProgress = 0
        decoder.setPaused(!rxEnabled)
    }
}
