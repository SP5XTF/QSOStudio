import Foundation
import AppKit

/// Sprawdzanie aktualizacji: najnowsze opublikowane wydanie na GitHubie (szkice i wersje testowe są pomijane).
/// Automatycznie przy każdym starcie i co 12 h przy otwartym programie (można wyłączyć), ręcznie z menu QSO Studio.
@MainActor
final class UpdateChecker {
    static let shared = UpdateChecker()

    /// Repozytorium z wydaniami (można zmienić: defaults write com.qsostudio.app update.repository właściciel/nazwa).
    static var repository: String {
        let custom = UserDefaults.standard.string(forKey: "update.repository")?.trimmingCharacters(in: .whitespaces) ?? ""
        return custom.contains("/") ? custom : "SP5XTF/QSOStudio"
    }
    static let autoKey = "update.autoCheck"
    private static let lastCheckKey = "update.lastCheck"
    private static let skippedKey = "update.skippedVersion"

    static var autoCheck: Bool { UserDefaults.standard.object(forKey: autoKey) as? Bool ?? true }

    private struct Release: Decodable {
        struct Asset: Decodable { let name: String; let browser_download_url: String }
        let tag_name: String
        let html_url: String
        let name: String?
        let assets: [Asset]
    }

    private var checking = false

    private var periodicTask: Task<Void, Never>?

    /// Po każdym starcie (5 s po uruchomieniu) i potem co 12 h, gdy program jest otwarty - cicho (komunikat tylko
    /// gdy jest nowsza wersja i nie została pominięta). Dotąd najwyżej raz na dobę i tylko przy starcie: przy
    /// programie otwartym kilka dni nowa wersja nie była w ogóle zauważana.
    func checkAtLaunch() {
        guard periodicTask == nil else { return }
        periodicTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 5_000_000_000)
            if Self.autoCheck { self?.check(manual: false) }
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 900 * 1_000_000_000)      // co kwadrans: czy minęło 12 h
                guard let self, Self.autoCheck else { continue }
                let last = UserDefaults.standard.double(forKey: Self.lastCheckKey)
                if Date().timeIntervalSince1970 - last >= 12 * 3600 { self.check(manual: false) }
            }
        }
    }

    /// Menu „Sprawdź aktualizacje…”: zawsze odpowiada (także „masz najnowszą wersję” i błędy sieci).
    func check(manual: Bool) {
        guard !checking else { return }
        checking = true
        var request = URLRequest(url: URL(string: "https://api.github.com/repos/\(Self.repository)/releases/latest")!)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("QSOStudio/\(ADIF.programVersion)", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 15
        URLSession.shared.dataTask(with: request) { data, response, error in
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            let release = data.flatMap { try? JSONDecoder().decode(Release.self, from: $0) }
            Task { @MainActor in
                self.checking = false
                UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: Self.lastCheckKey)
                guard let release, status == 200 else {
                    AppLog.warn("Aktualizacje", "GitHub \(Self.repository): kod \(status)\(error.map { ", " + $0.localizedDescription } ?? "")")
                    if manual {
                        let text: String
                        if status == 404 {
                            // GitHub: 404 - repozytorium prywatne / inna nazwa albo brak opublikowanego wydania
                            text = L("Na GitHubie ({1}) nie ma jeszcze opublikowanego wydania. Szkic (Draft) i wersja testowa (Pre-release) się nie liczą - opublikuj wydanie przyciskiem Publish release. Repozytorium musi być publiczne.", Self.repository)
                        } else {
                            text = error?.localizedDescription ?? L("Serwer GitHub odpowiedział kodem {1}.", status)
                        }
                        self.info(L("Nie udało się sprawdzić aktualizacji"), text)
                    }
                    return
                }
                self.handle(release, manual: manual)
            }
        }.resume()
    }

    private func handle(_ release: Release, manual: Bool) {
        let latest = release.tag_name.trimmingCharacters(in: CharacterSet(charactersIn: "vV "))
        let current = ADIF.programVersion
        AppLog.info("Aktualizacje", "na GitHubie \(latest), zainstalowana \(current)")
        guard Self.isNewer(latest, than: current) else {
            if manual { info(L("Masz najnowszą wersję"), L("QSO Studio {1} jest aktualne.", current)) }
            return
        }
        if !manual, UserDefaults.standard.string(forKey: Self.skippedKey) == latest { return }

        let dmg = release.assets.first { $0.name.lowercased().hasSuffix(".dmg") }
        let alert = NSAlert()
        alert.messageText = L("Dostępna nowa wersja QSO Studio {1}", latest)
        alert.informativeText = L("Masz wersję {1}. Pobierz DMG i przeciągnij QSO Studio do Aplikacji, zastępując starą wersję – dziennik i ustawienia zostają.", current)
        alert.addButton(withTitle: dmg != nil ? L("Pobierz DMG") : L("Otwórz stronę wydania"))
        alert.addButton(withTitle: L("Co nowego"))
        alert.addButton(withTitle: L("Później"))
        if !manual { alert.showsSuppressionButton = true; alert.suppressionButton?.title = L("Pomiń tę wersję") }
        NSApp.activate(ignoringOtherApps: true)
        let answer = alert.runModal()
        if alert.suppressionButton?.state == .on { UserDefaults.standard.set(latest, forKey: Self.skippedKey) }
        switch answer {
        case .alertFirstButtonReturn:
            if let url = URL(string: dmg?.browser_download_url ?? release.html_url) { NSWorkspace.shared.open(url) }
        case .alertSecondButtonReturn:
            if let url = URL(string: release.html_url) { NSWorkspace.shared.open(url) }
        default:
            break
        }
    }

    private func info(_ title: String, _ text: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = text
        alert.addButton(withTitle: "OK")
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }

    /// Porównanie wersji „0.9.27” > „0.9.26” (liczbowo, część po kropce; „1.0” > „0.9.99”).
    static func isNewer(_ a: String, than b: String) -> Bool {
        func parts(_ s: String) -> [Int] {
            s.split(whereSeparator: { !$0.isNumber && $0 != "." }).first.map {
                $0.split(separator: ".").map { Int($0) ?? 0 }
            } ?? []
        }
        let x = parts(a), y = parts(b)
        for i in 0..<max(x.count, y.count) {
            let p = i < x.count ? x[i] : 0, q = i < y.count ? y[i] : 0
            if p != q { return p > q }
        }
        return false
    }
}
