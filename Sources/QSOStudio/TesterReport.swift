import AppKit

// MARK: - Raport dla testerów: jedna paczka ZIP z opisem, środowiskiem, dziennikami i raportami awarii

/// Składa raport w folderze tymczasowym i pakuje go `ditto` do ZIP. Bez haseł (dzienniki są maskowane,
/// ustawienia z pęku kluczy nie są czytane) i bez dziennika łączności.
@MainActor
enum TesterReport {
    struct Options {
        var description = ""
        var includeCrashes = true
        var includeScreenshot = true
        var crashDays = 7
    }

    /// Pliki, które trafią do raportu (do podglądu w oknie): nazwa i rozmiar.
    static func plannedFiles(_ options: Options) -> [(name: String, bytes: Int)] {
        AppLog.flush()
        var list: [(String, Int)] = [("opis.txt", options.description.utf8.count), ("srodowisko.txt", environment().utf8.count)]
        for url in logFiles() { list.append((url.lastPathComponent, size(url))) }
        if options.includeCrashes {
            for url in crashReports(days: options.crashDays) { list.append(("awarie/" + url.lastPathComponent, size(url))) }
        }
        if options.includeScreenshot, mainWindow() != nil { list.append(("okno.png", 0)) }
        return list
    }

    static func logFiles() -> [URL] {
        let fm = FileManager.default
        let candidates = AppLog.app.allFiles + AppLog.cat.allFiles + [AppLog.folder.appendingPathComponent("hamlib.log")]
            + HangWatchdog.sampleFiles()
        return candidates.filter { fm.fileExists(atPath: $0.path) && size($0) > 0 }
    }

    /// Raporty awarii macOS dla QSO Studio z ostatnich dni (~/Library/Logs/DiagnosticReports).
    static func crashReports(days: Int) -> [URL] {
        let fm = FileManager.default
        // awarie: w folderze użytkownika; zawieszenia (wymuszone zakończenie, .hang / .spin) - zwykle w /Library
        let dirs = [fm.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/DiagnosticReports"),
                    URL(fileURLWithPath: "/Library/Logs/DiagnosticReports")]
        let cutoff = Date().addingTimeInterval(-Double(days) * 86400)
        let items = dirs.flatMap { (try? fm.contentsOfDirectory(at: $0, includingPropertiesForKeys: [.contentModificationDateKey])) ?? [] }
        return items.filter { url in
            let name = url.lastPathComponent
            guard name.hasPrefix("QSO Studio") || name.hasPrefix("QSOStudio") || name.hasPrefix("QSO_Studio") else { return false }
            let date = (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            return date > cutoff
        }
        .sorted { $0.lastPathComponent > $1.lastPathComponent }
        .prefix(10).map { $0 }
    }

    // MARK: Środowisko

    static func environment() -> String {
        let services = AppServices.shared
        let rig = services.rig
        let audio = services.audio
        var lines: [String] = []
        lines.append("QSO Studio \(ADIF.programVersion)")
        lines.append("Utworzono: \(AppLog.timestamp())")
        lines.append("macOS: \(ProcessInfo.processInfo.operatingSystemVersionString)")
        lines.append("Mac: \(sysctl("hw.model")) · \(sysctl("machdep.cpu.brand_string")) · RAM \(ProcessInfo.processInfo.physicalMemory / 1_073_741_824) GB")
        lines.append("Język programu: \(AppLanguage.current.rawValue) · motyw: \(AppTheme.current.rawValue) · zabezpieczenie TX: \(TXLock.enabled ? "tak" : "nie") · strefa: \(TimeZone.current.identifier)")
        lines.append("Program: \(Bundle.main.bundlePath)")
        lines.append("Hamlib wbudowany: \(HamlibLibrary.shared != nil ? "tak" : "nie")")
        lines.append("")
        lines.append("== Radiostacje")
        for profile in rig.profiles {
            let active = profile.id == rig.selectedProfile?.id ? "* " : "  "
            let link = profile.port.isEmpty ? "\(profile.host):\(profile.tcpPort)" : "\(profile.port) @ \(profile.baud)"
            lines.append("\(active)\(profile.name) – \(profile.model), \(profile.proto), \(link)")
        }
        lines.append("Stan: \(rig.status) · połączone: \(rig.isConnected ? "tak" : "nie")")
        lines.append("")
        lines.append("== Audio")
        lines.append("Z radia (RX): \(audio.radioInName)")
        lines.append("Do radia (TX): \(audio.radioOutName)")
        lines.append("Odsłuch: \(audio.speakerName)")
        lines.append("Wejścia: " + audio.inputs.map(\.name).joined(separator: ", "))
        lines.append("Wyjścia: " + audio.outputs.map(\.name).joined(separator: ", "))
        lines.append("")
        lines.append("== Moduły")
        lines.append("DX Cluster: \(services.cluster.status)")
        lines.append("Rotor: \(RotatorController.shared.enabled ? RotatorController.shared.connection.rawValue + " – " + RotatorController.shared.status : "wyłączony")")
        lines.append("ON4KST: \(KSTChat.shared.state == .connected ? KSTChat.shared.roomName : "rozłączony")")
        lines.append("QO-100: zapis NB \(QO100Station.shared.logEnabled ? "tak" : "nie"), WB \(QO100Station.shared.wbLog ? "tak" : "nie")")
        lines.append("Łączności w dzienniku: \(services.logbook.qsos.count)")
        return lines.joined(separator: "\n") + "\n"
    }

    private static func sysctl(_ name: String) -> String {
        var size = 0
        guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0 else { return "?" }
        var buffer = [CChar](repeating: 0, count: size)
        guard sysctlbyname(name, &buffer, &size, nil, 0) == 0 else { return "?" }
        return String(cString: buffer)
    }

    private static func size(_ url: URL) -> Int {
        (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int) ?? 0
    }

    // MARK: Zrzut okna

    static func mainWindow() -> NSWindow? {
        NSApp.windows.first { $0.isVisible && $0.title == "QSO Studio" }
            ?? NSApp.mainWindow ?? NSApp.windows.first { $0.isVisible && $0.canBecomeMain }
    }

    /// PNG zawartości okna (bez tła pulpitu i innych programów).
    static func screenshot(of window: NSWindow) -> Data? {
        guard let view = window.contentView?.superview ?? window.contentView else { return nil }
        guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return nil }
        view.cacheDisplay(in: view.bounds, to: rep)
        return rep.representation(using: .png, properties: [:])
    }

    // MARK: Paczka

    /// Tworzy ZIP w `destination`. Zwraca nil albo opis błędu.
    static func build(_ options: Options, to destination: URL) -> String? {
        AppLog.info("Raport", "tworzenie raportu dla testerów")
        AppLog.flush()
        let fm = FileManager.default
        let stamp = Self.fileStamp()
        let root = fm.temporaryDirectory.appendingPathComponent("QSOStudio-raport-\(UUID().uuidString)", isDirectory: true)
        let folder = root.appendingPathComponent("QSO-Studio-raport-\(stamp)", isDirectory: true)
        defer { try? fm.removeItem(at: root) }
        do {
            try fm.createDirectory(at: folder, withIntermediateDirectories: true)
            let description = options.description.trimmingCharacters(in: .whitespacesAndNewlines)
            try (description.isEmpty ? "(brak opisu)\n" : AppLog.redact(description) + "\n")
                .write(to: folder.appendingPathComponent("opis.txt"), atomically: true, encoding: .utf8)
            try environment().write(to: folder.appendingPathComponent("srodowisko.txt"), atomically: true, encoding: .utf8)
            for url in logFiles() {
                try fm.copyItem(at: url, to: folder.appendingPathComponent(url.lastPathComponent))
            }
            if options.includeCrashes {
                let crashes = crashReports(days: options.crashDays)
                if !crashes.isEmpty {
                    let dir = folder.appendingPathComponent("awarie", isDirectory: true)
                    try fm.createDirectory(at: dir, withIntermediateDirectories: true)
                    for url in crashes { try? fm.copyItem(at: url, to: dir.appendingPathComponent(url.lastPathComponent)) }
                }
            }
            if options.includeScreenshot, let window = mainWindow(), let png = screenshot(of: window) {
                try png.write(to: folder.appendingPathComponent("okno.png"))
            }
        } catch {
            return error.localizedDescription
        }
        try? fm.removeItem(at: destination)
        let ditto = Process()
        ditto.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
        ditto.arguments = ["-c", "-k", "--sequesterRsrc", "--keepParent", folder.path, destination.path]
        do {
            try ditto.run()
            ditto.waitUntilExit()
        } catch {
            return error.localizedDescription
        }
        guard ditto.terminationStatus == 0 else { return L("Pakowanie ZIP nie powiodło się (kod {1})", Int(ditto.terminationStatus)) }
        AppLog.info("Raport", "zapisano \(destination.lastPathComponent)")
        return nil
    }

    static func fileStamp() -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyyMMdd-HHmm"
        return f.string(from: Date())
    }

    /// Wpis startowy w dzienniku: wersja, system, radio.
    static func logStartup() {
        AppLog.info("Start", "QSO Studio \(ADIF.programVersion) · macOS \(ProcessInfo.processInfo.operatingSystemVersionString) · \(sysctl("hw.model"))")
    }
}
