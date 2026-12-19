import Foundation

// MARK: - Dziennik programu na dysku (dla testerów)

/// Plik dziennika z rotacją: `nazwa.log`, a po przekroczeniu rozmiaru `nazwa.1.log`, `nazwa.2.log` …
/// Zapis na osobnej kolejce (nie blokuje interfejsu), bezpieczny z wielu wątków.
final class LogFile: @unchecked Sendable {
    let url: URL
    let maxBytes: Int
    let keep: Int
    private let queue: DispatchQueue
    private var handle: FileHandle?
    private var size = 0

    init(url: URL, maxBytes: Int = 2_000_000, keep: Int = 3) {
        self.url = url
        self.maxBytes = maxBytes
        self.keep = max(1, keep)
        queue = DispatchQueue(label: "qsostudio.log." + url.lastPathComponent)
    }

    /// Pliki od najnowszego: nazwa.log, nazwa.1.log, …
    var allFiles: [URL] {
        [url] + (1..<keep).map { rotated($0) }
    }

    private func rotated(_ n: Int) -> URL {
        url.deletingPathExtension().appendingPathExtension("\(n)").appendingPathExtension(url.pathExtension)
    }

    func append(_ line: String) {
        let data = Data((line.hasSuffix("\n") ? line : line + "\n").utf8)
        queue.async { self.write(data) }
    }

    /// Czeka, aż wszystkie wpisy trafią na dysk (przed spakowaniem raportu, w testach).
    func flush() {
        queue.sync { try? handle?.synchronize() }
    }

    private func write(_ data: Data) {
        if handle == nil { open() }
        if size + data.count > maxBytes, size > 0 { rotate() }
        guard let handle else { return }
        do {
            try handle.write(contentsOf: data)
            size += data.count
        } catch {
            self.handle = nil
        }
    }

    private func open() {
        let fm = FileManager.default
        try? fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        if !fm.fileExists(atPath: url.path) { fm.createFile(atPath: url.path, contents: nil) }
        handle = try? FileHandle(forWritingTo: url)
        size = Int((try? handle?.seekToEnd()) ?? 0)
    }

    private func rotate() {
        try? handle?.close()
        handle = nil
        let fm = FileManager.default
        if keep > 1 {
            try? fm.removeItem(at: rotated(keep - 1))
            if keep > 2 {
                for n in stride(from: keep - 2, through: 1, by: -1) {
                    try? fm.moveItem(at: rotated(n), to: rotated(n + 1))
                }
            }
            try? fm.moveItem(at: url, to: rotated(1))
        } else {
            try? fm.removeItem(at: url)
        }
        open()
    }
}

/// Dziennik programu: `~/Library/Logs/QSO Studio/qsostudio.log` (zdarzenia modułów) i `cat.log` (komunikacja z radiem).
/// Hasła, tokeny i klucze są maskowane przed zapisem. Dołączany do „Raportu dla testerów”.
enum AppLog {
    enum Level: String { case info = "INFO", warn = "UWAGA", error = "BŁĄD" }

    nonisolated(unsafe) static var folder: URL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Logs/QSO Studio", isDirectory: true)

    nonisolated(unsafe) static var app = LogFile(url: folder.appendingPathComponent("qsostudio.log"))
    nonisolated(unsafe) static var cat = LogFile(url: folder.appendingPathComponent("cat.log"), maxBytes: 3_000_000, keep: 2)

    /// Przeniesienie dzienników do innego folderu (testy).
    static func use(folder: URL) {
        self.folder = folder
        app = LogFile(url: folder.appendingPathComponent("qsostudio.log"))
        cat = LogFile(url: folder.appendingPathComponent("cat.log"), maxBytes: 3_000_000, keep: 2)
    }

    static func info(_ module: String, _ message: String) { write(.info, module, message) }
    static func warn(_ module: String, _ message: String) { write(.warn, module, message) }
    static func error(_ module: String, _ message: String) { write(.error, module, message) }

    static func write(_ level: Level, _ module: String, _ message: String) {
        guard !message.isEmpty else { return }
        app.append("\(timestamp()) \(level.rawValue.padding(toLength: 5, withPad: " ", startingAt: 0)) [\(module)] \(redact(message))")
    }

    /// Linia dziennika CAT (już z czasem z RigController) - na dysk, z maskowaniem.
    static func catLine(_ line: String) {
        cat.append(timestamp() + " " + redact(line))
    }

    static func flush() {
        app.flush()
        cat.flush()
    }

    static func timestamp(_ date: Date = Date()) -> String {
        stampFormatter.string(from: date)
    }

    private static let stampFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "yyyy-MM-dd HH:mm:ss.SSS'Z'"
        return f
    }()

    // MARK: Maskowanie

    nonisolated(unsafe) private static var secrets: Set<String> = []
    private static let secretsLock = NSLock()

    /// Wartości, które nigdy nie mogą trafić do dziennika (hasła i klucze odczytane z pęku kluczy).
    static func registerSecret(_ value: String) {
        let v = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard v.count >= 4 else { return }
        secretsLock.lock(); secrets.insert(v); secretsLock.unlock()
    }

    private static let patterns: [NSRegularExpression] = [
        // password=…, pass: …, token=…, api_key=…, apikey=…, key=…, secret=…, pwd=…, auth=…
        #"(?i)\b(pass(?:word)?|pwd|token|api[_-]?key|apikey|secret|auth(?:orization)?|session[_-]?key|key)\b("?\s*[=:]\s*)("[^"]*"|'[^']*'|[^\s&,;}]+)"#,
        // Authorization: Bearer …
        #"(?i)\b(bearer)(\s+)([A-Za-z0-9._~+/=-]+)"#,
        // parametry URL: ?password=…&
        #"(?i)([?&](?:pass(?:word)?|pwd|token|key|api_?key|auth))(=)([^&\s]+)"#,
    ].compactMap { try? NSRegularExpression(pattern: $0) }

    static func redact(_ text: String) -> String {
        var s = text
        for re in patterns {
            s = re.stringByReplacingMatches(in: s, range: NSRange(s.startIndex..., in: s), withTemplate: "$1$2••••")
        }
        secretsLock.lock(); let known = secrets; secretsLock.unlock()
        for secret in known where s.contains(secret) {
            s = s.replacingOccurrences(of: secret, with: "••••")
        }
        return s
    }
}
