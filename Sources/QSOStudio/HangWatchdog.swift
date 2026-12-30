import Foundation

// MARK: - Strażnik zawieszeń wątku głównego (dla testerów)

/// Osobny wątek co pół sekundy sprawdza, czy wątek główny (interfejs) odpowiada. Gdy nie odpowiada dłużej niż
/// `threshold`, zapisuje w dzienniku programu ostrzeżenie i - raz na zawieszenie - zrzut stosów wszystkich wątków
/// (`/usr/bin/sample`) do pliku `zawieszenie-<czas>.txt` w folderze dzienników. Plik pokazuje, w której funkcji
/// program stoi, i trafia do „Raportu dla testerów”. Po odwieszeniu - wpis z czasem trwania.
final class HangWatchdog: @unchecked Sendable {
    static let shared = HangWatchdog()

    /// Po ilu sekundach bez odpowiedzi wątku głównego uznajemy zawieszenie.
    let threshold: TimeInterval
    /// Najwięcej zrzutów w jednym uruchomieniu (każdy to kilkaset KB).
    let maxSamples: Int

    private let lock = NSLock()
    private var lastPong = HangWatchdog.now()
    private var pingPending = false
    private var hangStart: Date?
    private var samplesTaken = 0
    private var thread: Thread?

    /// Zegar stojący podczas uśpienia Maca - dotąd uśpienie trafiało do dziennika jako wielominutowe zawieszenie.
    static func now() -> Date { Date(timeIntervalSinceReferenceDate: ProcessInfo.processInfo.systemUptime) }

    init(threshold: TimeInterval = 5, maxSamples: Int = 3) {
        self.threshold = threshold
        self.maxSamples = maxSamples
    }

    func start() {
        lock.lock(); defer { lock.unlock() }
        guard thread == nil else { return }
        lastPong = Self.now()
        let t = Thread { [weak self] in self?.loop() }
        t.name = "QSOStudio.HangWatchdog"
        t.qualityOfService = .utility
        thread = t
        t.start()
    }

    private func loop() {
        while true {
            Thread.sleep(forTimeInterval: 0.5)
            tick(now: Self.now())
        }
    }

    /// Jeden krok strażnika (wydzielony do testów).
    func tick(now: Date) {
        lock.lock()
        if !pingPending {
            pingPending = true
            lock.unlock()
            DispatchQueue.main.async { [weak self] in self?.pong() }
            lock.lock()
        }
        let silent = now.timeIntervalSince(lastPong)
        var startedHang = false
        var takeSample = false
        if silent >= threshold, hangStart == nil {
            hangStart = lastPong
            startedHang = true
            if samplesTaken < maxSamples { samplesTaken += 1; takeSample = true }
        }
        lock.unlock()
        guard startedHang else { return }
        AppLog.warn("Zawieszenie", String(format: "wątek główny nie odpowiada od %.0f s", silent))
        if takeSample { sample() }
        AppLog.flush()
    }

    private func pong() {
        lock.lock()
        let now = Self.now()
        lastPong = now
        pingPending = false
        let started = hangStart
        hangStart = nil
        lock.unlock()
        if let started {
            AppLog.warn("Zawieszenie", String(format: "wątek główny znów odpowiada po %.1f s", now.timeIntervalSince(started)))
        }
    }

    /// Pliki zrzutów zawieszeń (do raportu dla testerów), od najnowszego.
    static func sampleFiles() -> [URL] {
        let fm = FileManager.default
        guard let items = try? fm.contentsOfDirectory(at: AppLog.folder, includingPropertiesForKeys: nil) else { return [] }
        return items.filter { $0.lastPathComponent.hasPrefix("zawieszenie-") && $0.pathExtension == "txt" }
            .sorted { $0.lastPathComponent > $1.lastPathComponent }
    }

    /// Zrzut stosów: `sample <pid> 3` - 3 sekundy próbkowania wszystkich wątków. Starsze niż 5 ostatnich - usuwane.
    private func sample() {
        #if os(macOS)
        let tool = "/usr/bin/sample"
        guard FileManager.default.isExecutableFile(atPath: tool) else {
            AppLog.warn("Zawieszenie", "brak /usr/bin/sample - bez zrzutu stosów")
            return
        }
        let stamp = Self.stampFormatter.string(from: Date())
        let file = AppLog.folder.appendingPathComponent("zawieszenie-\(stamp).txt")
        try? FileManager.default.createDirectory(at: AppLog.folder, withIntermediateDirectories: true)
        let process = Process()
        process.executableURL = URL(fileURLWithPath: tool)
        process.arguments = [String(ProcessInfo.processInfo.processIdentifier), "3", "-mayDie", "-file", file.path]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        // bez czekania: strażnik dalej mierzy czas zawieszenia (dotąd stał razem z `sample` kilkanaście sekund)
        process.terminationHandler = { _ in
            AppLog.warn("Zawieszenie", "zrzut stosów: \(file.lastPathComponent)")
            for old in Self.sampleFiles().dropFirst(5) { try? FileManager.default.removeItem(at: old) }
            AppLog.flush()
        }
        do {
            try process.run()
        } catch {
            AppLog.warn("Zawieszenie", "nie udało się uruchomić sample: \(error.localizedDescription)")
        }
        #endif
    }

    private static let stampFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "yyyyMMdd-HHmmss'Z'"
        return f
    }()
}
