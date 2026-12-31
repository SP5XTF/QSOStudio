import Foundation

// JS8: prędkości, składanie wiadomości z ramek i lista słyszanych stacji - sama logika, bez dźwięku i widoków
// (testy na Linuksie: Tests/Linux/js8). Zasady składania wzięte z JS8Call (mainwindow.cpp, varicode.cpp; GPL-3.0).

/// Prędkości JS8. Kod liczbowy jest taki jak w JS8Call i w module C (`js8.h`).
enum JS8Speed: Int32, CaseIterable, Identifiable, Sendable {
    case slow = 4, normal = 0, fast = 1, turbo = 2, ultra = 8

    var id: Int32 { rawValue }
    /// Długość cyklu w sekundach.
    var period: Double {
        switch self {
        case .slow: return 30
        case .normal: return 15
        case .fast: return 10
        case .turbo: return 6
        case .ultra: return 4
        }
    }
    /// Nazwa jak w JS8Call.
    var name: String {
        switch self {
        case .slow: return "Slow"
        case .normal: return "Normal"
        case .fast: return "Fast"
        case .turbo: return "Turbo"
        case .ultra: return "Ultra"
        }
    }
    /// Jedna litera do listy wiadomości.
    var letter: String { String(name.prefix(1)) }
    /// Szerokość sygnału: 8 tonów co 12000 / (próbek na symbol).
    var bandwidth: Double {
        switch self {
        case .slow: return 25
        case .normal: return 50
        case .fast: return 80
        case .turbo: return 160
        case .ultra: return 250
        }
    }

    /// Częstotliwości wybierania (USB / DATA-U) według JS8Call (FrequencyList.cpp).
    static let dialFrequencies = [1_842_000, 3_578_000, 7_078_000, 10_130_000, 14_078_000, 18_104_000, 21_078_000,
                                  24_922_000, 28_078_000, 50_318_000, 144_178_000]
}

/// Jedna zdekodowana ramka (jeden cykl jednej stacji).
struct JS8Frame: Equatable, Sendable {
    enum Kind: Int32, Sendable { case unknown, heartbeat, cq, compound, compoundDirected, directed, data }

    var slot: Date
    var speed: JS8Speed
    var kind: Kind
    var isFirst: Bool
    var isLast: Bool
    var text: String
    var from = ""
    var to = ""
    var command = ""
    var grid = ""
    var report: Int?
    var snr = 0
    var dt = 0.0
    var freq = 0.0
    /// Dekod z wieloma poprawionymi bitami - JS8Call też takie oznacza.
    var lowQuality = false
}

/// Wiadomość złożona z kolejnych ramek na jednej częstotliwości.
struct JS8Message: Identifiable, Equatable, Sendable {
    enum State: Sendable {
        case receiving          // czekamy na dalszy ciąg
        case complete           // przyszła ostatnia ramka
        case broken             // stacja przestała nadawać albo zaczęła nową wiadomość
    }
    enum Checksum: Sendable { case none, ok, bad }

    var id = UUID()
    var start: Date
    var last: Date
    var speed: JS8Speed
    var freq: Double
    var snr: Int
    var dt: Double
    var text = ""
    var from = ""
    var to = ""
    var command = ""
    var grid = ""
    var report: Int?
    var isHeartbeat = false
    var isCQ = false
    var state = State.receiving
    var checksum = Checksum.none
    /// Brak początku albo którejś ramki w środku (w tekście „…”).
    var hasGaps = false
    var lowQuality = false
    var frames = 1
}

/// Stacja słyszana w tej sesji.
struct JS8Station: Identifiable, Equatable, Sendable {
    var call: String
    var grid = ""
    var snr = 0
    var freq = 0.0
    var speed = JS8Speed.normal
    var last: Date
    var id: String { call }
}

/// Składa ramki w wiadomości. Ramka należy do wiadomości, gdy ma tę samą prędkość, częstotliwość różną najwyżej
/// o 10 Hz (jak w JS8Call) i przyszła najwyżej 3 cykle po poprzedniej - pojedyncza zgubiona ramka nie rozrywa tekstu.
struct JS8Assembler {
    static let tolerance = 10.0
    static let maxCycles = 3

    private struct Open {
        var message: JS8Message
        var frames: [(frame: JS8Frame, gapBefore: Bool)]
    }
    private var open: [Open] = []

    /// Dodaje ramkę; zwraca nowe albo zmienione wiadomości (rozpoznawane po `id`). Ramki jednego cyklu mogą przyjść
    /// w dowolnej kolejności, ale cykle jednej prędkości - po kolei.
    mutating func add(_ frame: JS8Frame) -> [JS8Message] {
        var changed: [JS8Message] = []
        let near = open.indices.filter {
            open[$0].message.speed == frame.speed && abs(open[$0].message.freq - frame.freq) <= Self.tolerance
        }.min { abs(open[$0].message.freq - frame.freq) < abs(open[$1].message.freq - frame.freq) }

        if let i = near {
            let cycles = Int((frame.slot.timeIntervalSince(open[i].message.last) / frame.speed.period).rounded())
            if cycles <= 0 { return [] }                       // ten sam cykl: drugi dekod tego samego sygnału
            if frame.isFirst || cycles > Self.maxCycles {
                changed.append(close(i))                       // nowa wiadomość, poprzednia bez zakończenia
            } else {
                open[i].frames.append((frame, cycles > 1))
                update(i, with: frame)
                changed.append(open[i].message)
                if frame.isLast { open.remove(at: i) }
                return changed
            }
        }
        var item = Open(message: JS8Message(start: frame.slot, last: frame.slot, speed: frame.speed, freq: frame.freq,
                                            snr: frame.snr, dt: frame.dt),
                        frames: [(frame, !frame.isFirst)])
        item.message.frames = 0
        open.append(item)
        update(open.count - 1, with: frame)
        changed.append(open[open.count - 1].message)
        if frame.isLast { open.removeLast() }
        return changed
    }

    /// Zamyka wiadomości, których dalszy ciąg już nie przyjdzie.
    mutating func closeStale(now: Date) -> [JS8Message] {
        var changed: [JS8Message] = []
        for i in open.indices.reversed() {
            // cykl kończy się po `period`, dekod jest chwilę później
            let limit = open[i].message.speed.period * Double(Self.maxCycles + 1) + 3
            if now.timeIntervalSince(open[i].message.last) > limit { changed.append(close(i)) }
        }
        return changed
    }

    /// Zmiana częstotliwości radia: dalszy ciąg na tej samej częstotliwości audio byłby już z innej stacji.
    mutating func closeAll() -> [JS8Message] {
        var changed: [JS8Message] = []
        while !open.isEmpty { changed.append(close(open.count - 1)) }
        return changed
    }

    private mutating func close(_ i: Int) -> JS8Message {
        var message = open.remove(at: i).message
        message.state = .broken
        return message
    }

    private mutating func update(_ i: Int, with frame: JS8Frame) {
        var m = open[i].message
        m.last = frame.slot
        m.freq = frame.freq
        m.frames += 1
        m.snr = Int((Double(m.snr * (m.frames - 1) + frame.snr) / Double(m.frames)).rounded())
        m.lowQuality = m.lowQuality || frame.lowQuality
        m.isHeartbeat = m.isHeartbeat || frame.kind == .heartbeat
        m.isCQ = m.isCQ || frame.kind == .cq
        if frame.isLast { m.state = .complete }
        open[i].message = m
        render(i)
    }

    /// Tekst, nadawca i adresat od nowa ze wszystkich ramek wiadomości.
    private mutating func render(_ i: Int) {
        var m = open[i].message
        var header = ""                 // znaki i polecenie
        var body = ""                   // tekst z ramek danych
        var compounds: [String] = []    // znaki złożone z osobnych ramek, jeszcze niewykorzystane
        var gaps = false
        m.from = ""; m.to = ""; m.command = ""; m.report = nil
        for (frame, gap) in open[i].frames {
            if gap {
                gaps = true
                if header.isEmpty && body.isEmpty { body = "… " } else { body += " … " }
            }
            switch frame.kind {
            case .compound:
                compounds.append(frame.from)
                if !frame.grid.isEmpty { m.grid = frame.grid }
            case .heartbeat, .cq, .directed, .compoundDirected:
                var from = frame.from, to = frame.to
                // „<....>”: znak przyszedł w osobnej ramce - najpierw nadawca, potem adresat
                if (from.isEmpty || from.hasPrefix("<")), !compounds.isEmpty { from = compounds.removeFirst() }
                if to.hasPrefix("<"), !compounds.isEmpty { to = compounds.removeFirst() }
                if from.hasPrefix("<") { from = "" }
                if to.hasPrefix("<") { to = "" }
                m.from = from; m.to = to
                m.command = frame.command
                m.report = frame.report
                if !frame.grid.isEmpty { m.grid = frame.grid }
                header = Self.header(of: frame, from: from, to: to)
            case .data, .unknown:
                body += frame.text
            }
        }
        if header.isEmpty, let from = compounds.first {
            m.from = from
            header = from + ": "
        }
        if m.from.isEmpty, !gaps, let call = Self.leadingCall(body) { m.from = call }

        m.checksum = .none
        if m.state == .complete, !gaps, Self.checksummed.contains(m.command) {
            let trimmed = body.trimmingCharacters(in: .whitespaces)
            if let split = Self.splitChecksum(trimmed) {
                m.checksum = Self.checksum16(split.text) == split.sum ? .ok : .bad
                if m.checksum == .ok { body = split.text }
            }
        }
        if m.command == "GRID", let grid = Self.gridIn(body) { m.grid = grid }
        m.hasGaps = gaps
        m.text = Self.unescape(header + body).trimmingCharacters(in: .whitespaces)
        open[i].message = m
    }

    /// „ZNAK: ADRESAT POLECENIE ” - ze znakami z osobnych ramek wstawionymi we właściwe miejsca.
    private static func header(of frame: JS8Frame, from: String, to: String) -> String {
        var text = frame.text
        // ramka adresowana ma „NADAWCA: ADRESAT…”, a ramka ze znakiem złożonym samego adresata
        if let colon = text.range(of: ": "), frame.kind != .compoundDirected { text = String(text[colon.upperBound...]) }
        if !frame.to.isEmpty, text.hasPrefix(frame.to) { text = (to.isEmpty ? "?" : to) + text.dropFirst(frame.to.count) }
        while text.hasSuffix("  ") { text.removeLast() }       // zwykły tekst do stacji ma dwa odstępy po znaku
        return (from.isEmpty ? "?" : from) + ": " + text
    }

    // MARK: Suma kontrolna i znaki spoza ASCII

    /// Polecenia, po których nadawca dopisuje na końcu tekstu odstęp i 3 znaki CRC-16.
    static let checksummed: Set<String> = ["MSG", "MSG TO:", "QUERY", "QUERY MSGS", "QUERY MSGS?", "QUERY CALL", ">", "CMD"]

    private static func splitChecksum(_ text: String) -> (text: String, sum: String)? {
        guard text.count >= 5 else { return nil }
        return (String(text.dropLast(4)), String(text.suffix(3)))
    }

    /// CRC-16/KERMIT zapisany trzema znakami alfabetu JS8Call (podstawa 41).
    static func checksum16(_ text: String) -> String {
        var crc: UInt16 = 0
        for byte in text.utf8 {
            crc ^= UInt16(byte)
            for _ in 0..<8 { crc = crc & 1 != 0 ? (crc >> 1) ^ 0x8408 : crc >> 1 }
        }
        let alphabet = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ+-./?")
        let value = Int(crc)
        return String([alphabet[value / 1681], alphabet[value % 1681 / 41], alphabet[value % 41]])
    }

    /// JS8Call wysyła litery spoza swojego alfabetu jako „\U0142” albo „U+0142”.
    static func unescape(_ text: String) -> String {
        guard text.contains("\\") || text.contains("+") else { return text }
        let c = Array(text)
        var units: [UInt16] = []
        var i = 0
        while i < c.count {
            let marked = i + 5 < c.count
                && ((c[i] == "\\" && (c[i + 1] == "U" || c[i + 1] == "u"))
                    || ((c[i] == "U" || c[i] == "u") && c[i + 1] == "+"))
            if marked, c[(i + 2)...(i + 5)].allSatisfy({ $0.isASCII && $0.isHexDigit }),
               let unit = UInt16(String(c[(i + 2)...(i + 5)]), radix: 16), unit >= 0x20 {
                units.append(unit)
                i += 6
            } else {
                units.append(contentsOf: String(c[i]).utf16)
                i += 1
            }
        }
        return String(decoding: units, as: UTF16.self)          // znaki spoza BMP to dwie jednostki obok siebie
    }

    // MARK: Znaki i lokatory

    /// Znak na początku tekstu: „SP5XTF: DZIEŃ DOBRY”.
    static func leadingCall(_ text: String) -> String? {
        guard let colon = text.firstIndex(of: ":") else { return nil }
        let call = String(text[..<colon])
        return isCallsign(call) ? call : nil
    }

    static func isCallsign(_ s: String) -> Bool {
        guard (3...11).contains(s.count), s.contains(where: \.isNumber), s.contains(where: \.isLetter) else { return false }
        return s.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "/") }
    }

    private static func gridIn(_ text: String) -> String? {
        for word in text.split(separator: " ") {
            let c = Array(word.uppercased())
            guard c.count == 4 || c.count == 6 || c.count == 8 else { continue }
            if ("A"..."R").contains(c[0]), ("A"..."R").contains(c[1]), c[2].isNumber, c[3].isNumber { return String(c.prefix(6)) }
        }
        return nil
    }
}

/// Słyszane stacje: ostatni raport, częstotliwość i lokator.
struct JS8Heard {
    private(set) var stations: [String: JS8Station] = [:]

    /// Niepewne dekody nie trafiają na listę - mogą mieć przekłamany znak.
    mutating func add(_ m: JS8Message) {
        guard !m.lowQuality, JS8Assembler.isCallsign(m.from) else { return }
        var s = stations[m.from] ?? JS8Station(call: m.from, last: m.last)
        if m.last < s.last { return }
        if !m.grid.isEmpty { s.grid = m.grid }
        s.snr = m.snr; s.freq = m.freq; s.speed = m.speed; s.last = m.last
        stations[m.from] = s
    }

    mutating func clear() { stations = [:] }
}
