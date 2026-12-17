import AppKit
import PDFKit

// MARK: - Druk kart QSL i etykiet

/// Kolejka papierowych QSL i wydruk do PDF: etykiety (arkusze Avery A4 / Letter, rolka Brother) albo karty QSL
/// 14 × 9 cm (strona odwrotna z tabelą łączności). Łączności z tą samą stacją (i tym samym managerem)
/// trafiają na jedną kartę / etykietę - do „max na kartę”. Po druku: QSL_SENT=Y, QSLSDATE, QSL_SENT_VIA.
@MainActor
final class QSLPrintModel: ObservableObject {
    static let shared = QSLPrintModel()

    enum Source: String, CaseIterable, Identifiable {
        case requested, unsentSince
        var id: String { rawValue }
        var title: String { self == .requested ? L("Do wysłania (QSL_SENT = R / Q)") : L("Niewysłane od daty") }
    }

    /// Format wydruku: wymiary w mm.
    struct Format: Identifiable, Hashable {
        let id: String
        let name: String
        let pageW: Double, pageH: Double
        let columns: Int, rows: Int
        let itemW: Double, itemH: Double
        let left: Double, top: Double
        let pitchX: Double, pitchY: Double
        let isCard: Bool
        var perPage: Int { columns * rows }
    }

    static let formats: [Format] = [
        Format(id: "L7160", name: "Avery L7160 (A4, 3 × 7, 63,5 × 38,1 mm)", pageW: 210, pageH: 297, columns: 3, rows: 7,
               itemW: 63.5, itemH: 38.1, left: 7.25, top: 15.15, pitchX: 66.04, pitchY: 38.1, isCard: false),
        Format(id: "L7159", name: "Avery L7159 (A4, 3 × 8, 63,5 × 33,9 mm)", pageW: 210, pageH: 297, columns: 3, rows: 8,
               itemW: 63.5, itemH: 33.9, left: 7.25, top: 12.9, pitchX: 66.04, pitchY: 33.9, isCard: false),
        Format(id: "L7161", name: "Avery L7161 (A4, 3 × 6, 63,5 × 46,6 mm)", pageW: 210, pageH: 297, columns: 3, rows: 6,
               itemW: 63.5, itemH: 46.6, left: 7.25, top: 8.7, pitchX: 66.04, pitchY: 46.6, isCard: false),
        Format(id: "L7163", name: "Avery L7163 (A4, 2 × 7, 99,1 × 38,1 mm)", pageW: 210, pageH: 297, columns: 2, rows: 7,
               itemW: 99.1, itemH: 38.1, left: 4.65, top: 15.15, pitchX: 101.6, pitchY: 38.1, isCard: false),
        Format(id: "L7165", name: "Avery L7165 (A4, 2 × 4, 99,1 × 67,7 mm)", pageW: 210, pageH: 297, columns: 2, rows: 4,
               itemW: 99.1, itemH: 67.7, left: 4.65, top: 13.1, pitchX: 101.6, pitchY: 67.7, isCard: false),
        Format(id: "5160", name: "Avery 5160 (Letter, 3 × 10, 66,7 × 25,4 mm)", pageW: 215.9, pageH: 279.4, columns: 3, rows: 10,
               itemW: 66.7, itemH: 25.4, left: 4.76, top: 12.7, pitchX: 69.85, pitchY: 25.4, isCard: false),
        Format(id: "DK11208", name: L("Brother DK-11208 (rolka, 90 × 38 mm)"), pageW: 90, pageH: 38, columns: 1, rows: 1,
               itemW: 90, itemH: 38, left: 0, top: 0, pitchX: 90, pitchY: 38, isCard: false),
        Format(id: "card", name: L("Karta QSL 14 × 9 cm (jedna na stronę)"), pageW: 140, pageH: 90, columns: 1, rows: 1,
               itemW: 140, itemH: 90, left: 0, top: 0, pitchX: 140, pitchY: 90, isCard: true),
        Format(id: "card3", name: L("Karty QSL 14 × 9 cm, 3 na A4 (do przycięcia)"), pageW: 210, pageH: 297, columns: 1, rows: 3,
               itemW: 140, itemH: 90, left: 35, top: 13.5, pitchX: 140, pitchY: 90, isCard: true),
    ]

    /// Jedna karta / etykieta: stacja, manager i do kilku łączności.
    struct Item: Identifiable {
        let id = UUID()
        let call: String
        let via: String
        let country: String
        let qsos: [QSO]
        /// Stacja potwierdziła już łączność (QSL_RCVD = Y) - „TNX QSL”, inaczej „PSE QSL”.
        var received: Bool { qsos.contains { ($0.extra["QSL_RCVD"] ?? "").uppercased() == "Y" } }
    }

    private let d = UserDefaults.standard

    @Published var source: Source { didSet { d.set(source.rawValue, forKey: "qslprint.source") } }
    @Published var since: Date { didSet { d.set(since, forKey: "qslprint.since") } }
    @Published var formatID: String { didSet { d.set(formatID, forKey: "qslprint.format") } }
    @Published var maxPerItem: Int { didSet { d.set(maxPerItem, forKey: "qslprint.max") } }
    /// Pierwsza wolna etykieta na arkuszu (1 = lewy górny róg) - do zaczętych arkuszy.
    @Published var startPosition: Int = 1
    @Published var sortByCountry: Bool { didSet { d.set(sortByCountry, forKey: "qslprint.byCountry") } }
    @Published var showFrequency: Bool { didSet { d.set(showFrequency, forKey: "qslprint.freq") } }
    @Published var message: String { didSet { d.set(message, forKey: "qslprint.message") } }
    @Published var sentVia: String { didSet { d.set(sentVia, forKey: "qslprint.via") } }
    /// Obraz w tle karty (np. logo, zdjęcie) - rysowany blado pod tekstem.
    @Published var cardImagePath: String { didSet { d.set(cardImagePath, forKey: "qslprint.image") } }
    @Published var excluded: Set<QSO.ID> = []

    private init() {
        source = Source(rawValue: d.string(forKey: "qslprint.source") ?? "") ?? .requested
        since = d.object(forKey: "qslprint.since") as? Date ?? Calendar.current.date(byAdding: .month, value: -1, to: Date())!
        formatID = d.string(forKey: "qslprint.format") ?? "L7160"
        maxPerItem = d.object(forKey: "qslprint.max") as? Int ?? 4
        sortByCountry = d.object(forKey: "qslprint.byCountry") as? Bool ?? true
        showFrequency = d.object(forKey: "qslprint.freq") as? Bool ?? false
        message = d.string(forKey: "qslprint.message") ?? "TNX QSO 73"
        sentVia = d.string(forKey: "qslprint.via") ?? "B"
        cardImagePath = d.string(forKey: "qslprint.image") ?? ""
    }

    var format: Format { Self.formats.first { $0.id == formatID } ?? Self.formats[0] }

    // MARK: Kolejka

    /// Łączności do wysłania wg wybranego źródła (bez wykluczonych checkboksem).
    func candidates(in logbook: LogbookStore) -> [QSO] {
        logbook.qsos.filter { qso in
            let sent = (qso.extra["QSL_SENT"] ?? "").uppercased()
            switch source {
            case .requested: return sent == "R" || sent == "Q"
            case .unsentSince: return qso.start >= since && (sent.isEmpty || sent == "N" || sent == "R" || sent == "Q")
            }
        }
        .sorted { $0.start < $1.start }
    }

    func items(in logbook: LogbookStore) -> [Item] {
        let list = candidates(in: logbook).filter { !excluded.contains($0.id) }
        var groups: [String: [QSO]] = [:]
        var order: [String] = []
        for qso in list {
            let via = (qso.extra["QSL_VIA"] ?? "").uppercased().trimmingCharacters(in: .whitespaces)
            let key = qso.call.uppercased() + "|" + via
            if groups[key] == nil { order.append(key) }
            groups[key, default: []].append(qso)
        }
        var result: [Item] = []
        for key in order {
            let qsos = groups[key] ?? []
            let parts = key.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
            for start in stride(from: 0, to: qsos.count, by: max(1, maxPerItem)) {
                let chunk = Array(qsos[start..<min(qsos.count, start + max(1, maxPerItem))])
                result.append(Item(call: parts[0], via: parts.count > 1 ? parts[1] : "", country: chunk[0].country, qsos: chunk))
            }
        }
        return result.sorted {
            if sortByCountry, $0.country != $1.country { return $0.country < $1.country }
            return $0.call < $1.call
        }
    }

    /// Po wydruku: QSL_SENT=Y, data wysłania i sposób (B - biuro, D - direct, M - manager).
    func markSent(_ items: [Item], in logbook: LogbookStore) {
        let day = Self.adifDay.string(from: Date())
        var changed: [QSO] = []
        for item in items {
            for var qso in item.qsos {
                qso.extra["QSL_SENT"] = "Y"
                qso.extra["QSLSDATE"] = day
                qso.extra["QSL_SENT_VIA"] = sentVia
                changed.append(qso)
            }
        }
        logbook.update(changed)
        excluded.removeAll()
    }

    /// Z dziennika: łączności do kolejki papierowych QSL (QSL_SENT=R) albo z powrotem „nie wysyłać”.
    static func setQueued(_ ids: Set<QSO.ID>, queued: Bool, in logbook: LogbookStore) {
        let list = logbook.qsos.filter { ids.contains($0.id) }.map { qso -> QSO in
            var q = qso
            if queued { q.extra["QSL_SENT"] = "R" } else if (q.extra["QSL_SENT"] ?? "").uppercased() != "Y" { q.extra["QSL_SENT"] = "N" }
            return q
        }
        logbook.update(list)
    }

    static let adifDay: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "yyyyMMdd"
        return f
    }()

    // MARK: PDF

    struct Station {
        var call: String, name: String, qth: String, grid: String, country: String, cq: String, itu: String
    }

    func station(_ logbook: LogbookStore) -> Station {
        let profile = StationProfileStore.shared.active
        func pick(_ a: String?, _ b: String) -> String { (a?.isEmpty == false ? a! : b) }
        return Station(call: pick(profile?.call, logbook.myCall).uppercased(),
                       name: pick(profile?.operatorName, logbook.myName),
                       qth: pick(profile?.qth, logbook.myQTH),
                       grid: pick(profile?.grid, logbook.myGrid).uppercased(),
                       country: pick(profile?.country, logbook.myCountry),
                       cq: pick(profile?.cqZone, logbook.myCQZone),
                       itu: pick(profile?.ituZone, logbook.myITUZone))
    }

    func pdf(items: [Item], logbook: LogbookStore) -> Data {
        QSLRenderer(format: format, station: station(logbook), message: message, showFrequency: showFrequency,
                    startPosition: format.perPage > 1 ? max(1, min(startPosition, format.perPage)) : 1,
                    background: cardImagePath.isEmpty ? nil : NSImage(contentsOfFile: cardImagePath))
            .render(items)
    }
}

/// Rysowanie stron PDF (CoreGraphics; współrzędne w punktach, oś Y w dół).
struct QSLRenderer {
    let format: QSLPrintModel.Format
    let station: QSLPrintModel.Station
    let message: String
    let showFrequency: Bool
    let startPosition: Int
    let background: NSImage?

    static let mm = 72.0 / 25.4

    func render(_ items: [QSLPrintModel.Item]) -> Data {
        let data = NSMutableData()
        var box = CGRect(x: 0, y: 0, width: format.pageW * Self.mm, height: format.pageH * Self.mm)
        guard let consumer = CGDataConsumer(data: data as CFMutableData),
              let ctx = CGContext(consumer: consumer, mediaBox: &box, nil) else { return Data() }
        var slot = startPosition - 1
        var index = 0
        while index < items.count {
            ctx.beginPDFPage(nil)
            ctx.saveGState()
            ctx.translateBy(x: 0, y: box.height)
            ctx.scaleBy(x: 1, y: -1)
            let ns = NSGraphicsContext(cgContext: ctx, flipped: true)
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = ns
            while slot < format.perPage, index < items.count {
                let col = slot % format.columns, row = slot / format.columns
                let rect = CGRect(x: (format.left + Double(col) * format.pitchX) * Self.mm,
                                  y: (format.top + Double(row) * format.pitchY) * Self.mm,
                                  width: format.itemW * Self.mm, height: format.itemH * Self.mm)
                if format.isCard { drawCard(items[index], in: rect, ctx: ctx) } else { drawLabel(items[index], in: rect) }
                slot += 1
                index += 1
            }
            NSGraphicsContext.restoreGraphicsState()
            ctx.restoreGState()
            ctx.endPDFPage()
            slot = 0
        }
        ctx.closePDF()
        return data as Data
    }

    // MARK: Elementy

    private func font(_ size: CGFloat, _ weight: NSFont.Weight = .regular, mono: Bool = false) -> NSFont {
        mono ? NSFont.monospacedSystemFont(ofSize: size, weight: weight) : NSFont.systemFont(ofSize: size, weight: weight)
    }

    @discardableResult
    private func text(_ s: String, _ rect: CGRect, _ font: NSFont, align: NSTextAlignment = .left,
                      color: NSColor = .black) -> CGFloat {
        let style = NSMutableParagraphStyle()
        style.alignment = align
        style.lineBreakMode = .byTruncatingTail
        let attr: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color, .paragraphStyle: style]
        (s as NSString).draw(in: rect, withAttributes: attr)
        return font.ascender - font.descender + font.leading
    }

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "dd.MM.yyyy"
        return f
    }()
    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "HH:mm"
        return f
    }()

    private func freqText(_ q: QSO) -> String {
        if showFrequency, q.freqHz > 0 { return String(format: "%.3f", Double(q.freqHz) / 1e6) }
        return q.band.uppercased()
    }

    /// Etykieta: „To: ZNAK” (via manager), tabela łączności, PSE/TNX QSL i mój znak.
    private func drawLabel(_ item: QSLPrintModel.Item, in r: CGRect) {
        let pad = 2.2 * Self.mm
        let inner = r.insetBy(dx: pad, dy: pad * 0.8)
        let small = max(5.5, min(8, inner.height / 13))
        var y = inner.minY
        let head = font(small * 1.7, .bold)
        text("To: " + item.call, CGRect(x: inner.minX, y: y, width: inner.width * 0.62, height: head.pointSize * 1.3), head)
        text(item.received ? "TNX QSL" : "PSE QSL",
             CGRect(x: inner.minX, y: y + head.pointSize * 0.35, width: inner.width, height: small * 1.4),
             font(small, .bold), align: .right)
        y += head.pointSize * 1.25
        if !item.via.isEmpty {
            text("via " + item.via, CGRect(x: inner.minX, y: y, width: inner.width, height: small * 1.4), font(small, .semibold))
            y += small * 1.3
        }
        // tabela: data, UTC, pasmo/MHz, emisja, RST
        let cols: [(String, CGFloat)] = [(L("Data"), 0.30), ("UTC", 0.15), (showFrequency ? "MHz" : L("Pasmo"), 0.22),
                                         (L("Emisja"), 0.17), ("RST", 0.16)]
        let mono = font(small, .regular, mono: true)
        var x = inner.minX
        for (title, w) in cols {
            text(title, CGRect(x: x, y: y, width: inner.width * w, height: small * 1.3), font(small * 0.85, .semibold),
                 color: .darkGray)
            x += inner.width * w
        }
        y += small * 1.2
        let footerH = small * 1.3
        for q in item.qsos where y + small * 1.25 <= inner.maxY - footerH {
            let values = [Self.dateFormatter.string(from: q.start), Self.timeFormatter.string(from: q.start), freqText(q),
                          q.modeLabel, q.rstSent]
            x = inner.minX
            for (value, col) in zip(values, cols) {
                text(value, CGRect(x: x, y: y, width: inner.width * col.1, height: small * 1.3), mono)
                x += inner.width * col.1
            }
            y += small * 1.2
        }
        text("de " + station.call + (message.isEmpty ? "" : "  " + message),
             CGRect(x: inner.minX, y: inner.maxY - footerH, width: inner.width, height: footerH), font(small * 0.9),
             color: .darkGray)
    }

    /// Karta QSL (strona odwrotna): moja stacja, „To Radio”, tabela łączności, PSE/TNX, komunikat, podpis.
    private func drawCard(_ item: QSLPrintModel.Item, in r: CGRect, ctx: CGContext) {
        if let background {
            NSGraphicsContext.current?.saveGraphicsState()
            background.draw(in: r, from: .zero, operation: .sourceOver, fraction: 0.18, respectFlipped: true, hints: nil)
            NSGraphicsContext.current?.restoreGraphicsState()
        }
        // cienka ramka (linia cięcia przy kilku kartach na A4)
        ctx.setStrokeColor(NSColor.lightGray.cgColor)
        ctx.setLineWidth(0.4)
        ctx.stroke(r)
        let m = 6 * Self.mm
        let inner = r.insetBy(dx: m, dy: m * 0.8)
        var y = inner.minY
        text(station.call, CGRect(x: inner.minX, y: y, width: inner.width * 0.6, height: 30), font(24, .heavy))
        let right = [station.name, station.qth, station.country].filter { !$0.isEmpty }.joined(separator: "\n")
        text(right, CGRect(x: inner.minX + inner.width * 0.45, y: y, width: inner.width * 0.55, height: 40),
             font(8.5), align: .right)
        y += 28
        let zones = [station.grid.isEmpty ? nil : "Loc " + station.grid,
                     station.cq.isEmpty ? nil : "CQ " + station.cq,
                     station.itu.isEmpty ? nil : "ITU " + station.itu].compactMap { $0 }.joined(separator: "   ")
        text(zones, CGRect(x: inner.minX, y: y, width: inner.width, height: 12), font(8.5, .medium), color: .darkGray)
        y += 16
        // „To Radio”
        let boxRect = CGRect(x: inner.minX, y: y, width: inner.width * 0.55, height: 24)
        ctx.setStrokeColor(NSColor.black.cgColor)
        ctx.setLineWidth(0.8)
        ctx.stroke(boxRect)
        text("To Radio", CGRect(x: boxRect.minX + 4, y: boxRect.minY + 7, width: 50, height: 12), font(8, .semibold))
        text(item.call, CGRect(x: boxRect.minX + 52, y: boxRect.minY + 2, width: boxRect.width - 56, height: 22), font(16, .bold))
        if !item.via.isEmpty {
            text("via " + item.via, CGRect(x: boxRect.maxX + 8, y: boxRect.minY + 7, width: inner.width * 0.4, height: 12),
                 font(9, .semibold))
        }
        y += 30
        // tabela łączności
        let cols: [(String, CGFloat)] = [(L("Data"), 0.22), ("UTC", 0.12), (showFrequency ? "MHz" : L("Pasmo"), 0.18),
                                         (L("Emisja"), 0.16), ("RST", 0.12), ("QSL", 0.20)]
        let rowH: CGFloat = 12.5
        let tableTop = y
        var x = inner.minX
        for (title, w) in cols {
            text(title, CGRect(x: x + 2, y: y + 2, width: inner.width * w - 4, height: rowH), font(7.5, .semibold), align: .center)
            x += inner.width * w
        }
        y += rowH
        let mono = font(8.5, .regular, mono: true)
        for q in item.qsos {
            let values = [Self.dateFormatter.string(from: q.start), Self.timeFormatter.string(from: q.start), freqText(q),
                          q.modeLabel, q.rstSent, item.received ? "TNX" : "PSE"]
            x = inner.minX
            for (value, col) in zip(values, cols) {
                text(value, CGRect(x: x + 2, y: y + 2, width: inner.width * col.1 - 4, height: rowH), mono, align: .center)
                x += inner.width * col.1
            }
            y += rowH
        }
        // linie tabeli
        ctx.setLineWidth(0.5)
        ctx.stroke(CGRect(x: inner.minX, y: tableTop, width: inner.width, height: y - tableTop))
        var lineY = tableTop + rowH
        while lineY < y - 0.5 {
            ctx.move(to: CGPoint(x: inner.minX, y: lineY)); ctx.addLine(to: CGPoint(x: inner.maxX, y: lineY))
            lineY += rowH
        }
        x = inner.minX
        for (_, w) in cols.dropLast() {
            x += inner.width * w
            ctx.move(to: CGPoint(x: x, y: tableTop)); ctx.addLine(to: CGPoint(x: x, y: y))
        }
        ctx.strokePath()
        // stopka
        text(message, CGRect(x: inner.minX, y: inner.maxY - 14, width: inner.width * 0.6, height: 14), font(9, .medium))
        text("73 de " + station.call, CGRect(x: inner.minX + inner.width * 0.5, y: inner.maxY - 14, width: inner.width * 0.5,
                                            height: 14), font(9, .semibold), align: .right)
    }
}
