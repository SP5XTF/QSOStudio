import SwiftUI
import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var signalSources: [DispatchSourceSignal] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        TesterReport.logStartup()                           // dziennik programu: wersja, system, Mac
        HangWatchdog.shared.start()                         // zawieszenia interfejsu: wpis i zrzut stosów
        Keychain.warmUp()                                   // hasła z pęku kluczy - w tle, nie przy wysyłce QSO
        UpdateChecker.shared.checkAtLaunch()                // nowa wersja na GitHubie (przy starcie i co 12 h)
        RotatorController.shared.start()                    // rotor anteny (jeśli włączony)
        // Ikona w Docku przy uruchamianiu z Xcode / swift run (w .app ikonę daje Info.plist).
        if Bundle.main.bundleURL.pathExtension != "app",
           let url = Bundle.module.url(forResource: "AppIcon", withExtension: "png"), let icon = NSImage(contentsOf: url) {
            NSApp.applicationIconImage = icon
        }
        // Ctrl+C w Terminalu (swift run) lub kill: normalne zamknięcie - dziennik zdąży się zapisać.
        for sig in [SIGINT, SIGTERM] {
            signal(sig, SIG_IGN)
            let source = DispatchSource.makeSignalSource(signal: sig, queue: .main)
            source.setEventHandler { NSApp.terminate(nil) }
            source.resume()
            signalSources.append(source)
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        AppLog.info("Start", "zamknięcie programu")
        AppLog.flush()
        WindowLayouts.shared.saveLast()                     // układ okien - do przywrócenia przy starcie
        DockOnCloseWatcher.terminating = true               // okna Dziennika / Karty nie wracają do okna głównego
        LogbookStore.active?.flushSave()
        Keychain.flush()                                    // hasło wpisane tuż przed zamknięciem
        // PTT zwalnia port szeregowy (komenda przy zamykaniu); rigctld - tutaj
        let services = AppServices.shared
        if services.rig.transmitting { services.rig.ptt(false) }
        services.audio.rememberRig()                         // zmiana tuż przed zamknięciem
        services.audio.stopAll()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

/// Obiekty współdzielone przez okna, tworzone raz przy starcie (bez obserwacji przez App - publikacje
/// dziennika czy radia nie przebudowują całej sceny; widoki obserwują je same).
@MainActor
final class AppServices {
    static let shared = AppServices()
    let logbook = LogbookStore()
    let qrz = QRZClient()
    let uploader = LogUploader()
    let rig = RigController()
    let cluster = DXClusterClient()
    let pota = POTAManager()
    // audio USB radia i emisje (działają z każdym radiem: PTT przez CAT, dźwięk przez kodek USB)
    let audio = AudioManager()
    let ft8 = FT8Manager()
    let js8 = JS8Manager()
    let cw = CWManager()
    let rtty = RTTYManager()
    let psk = PSKManager()
    let sstv = SSTVManager()
    let contest = ContestManager()

    /// Jednorazowe połączenie usług (okno główne przy pierwszym pokazaniu).
    private var started = false
    func start() {
        guard !started else { return }
        started = true
        audio.attach(rig: rig)                               // ustawienia audio osobno dla każdego radia
        uploader.attach(logbook)                             // automatyczna wysyłka nowych QSO do serwisów
        QSLDownloader.shared.attach(store: logbook, uploader: uploader)
        QSLDownloader.shared.startAuto()                     // potwierdzenia QSL raz dziennie w tle
        WorkedIndexStore.shared.attach(logbook)              // stan krajów dla DX Cluster i POTA
        StationProfileStore.shared.ensureDefault(from: logbook)  // profil „Dom” z dotychczasowych danych
        WSJTXBroadcaster.shared.restart()                         // UDP jak WSJT-X (GridTracker), jeśli włączone
        RFScopeController.shared.attach(rig: rig)                 // skop RF: FT-710 (FT4222) albo Icom CI-V
        CATShareServer.shared.attach(rig: rig)                    // CAT Share (rigctld 4532), jeśli włączony
        // baza krajów (cty.dat): nowa instalacja nie ma pliku - pobierz; potem odświeżaj co 14 dni
        let cty = CTYDatabase.shared
        if cty.table == nil || (cty.fileDate.map { Date().timeIntervalSince($0) > 14 * 86_400 } ?? true) {
            cty.update()
        }
        AlertCenter.shared.attach(cluster: cluster)
        pota.attach(cat: rig, logbook: logbook)
        pota.start()
        let book = logbook
        sstv.attach(audio: audio, cat: rig, callsign: { book.myCall })
        cw.attach(audio: audio, cat: rig, logbook: logbook)
        rtty.attach(audio: audio, cat: rig, logbook: logbook)
        psk.attach(audio: audio, cat: rig, logbook: logbook)
        ft8.attach(audio: audio, cat: rig, logbook: logbook)
        ft8.setTXArmed(rig.txArmed)
        js8.attach(audio: audio, cat: rig, logbook: logbook, ft8: ft8)
        contest.attach(logbook: logbook, cat: rig, qrz: qrz)
        cluster.autoConnectAll(fallbackCall: logbook.myCall)      // główny i dodatkowe węzły
        rig.startAutoConnect()
    }
}

@main
struct QSOStudioApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    private var services: AppServices { AppServices.shared }

    init() {
        AppLanguage.applySystemLanguage()
        Self.migrateDataDirectory()                          // przed utworzeniem dziennika i innych usług
        Self.migrateLegacySettings()
        AppTheme.current.apply()                              // motyw przed pierwszym oknem - bez błysku jasnego tła
        NSApplication.shared.setActivationPolicy(.regular)    // uruchamianie przez `swift run` (bez .app)
    }

    var body: some Scene {
        // Pierwsze okno: dziennik łączności z usługami, pasek radia, DX Cluster i POTA.
        WindowGroup("QSO Studio") {
            MainView(rig: services.rig, cluster: services.cluster, pota: services.pota)
                .environmentObject(services.logbook)
                .environmentObject(services.qrz)
                .environmentObject(services.uploader)
                .onAppear { NSApp.activate(ignoringOtherApps: true) }
        }
        .windowResizability(.contentMinSize)
        .commands {
            ProfileCommands()                         // menu programu: Profil stacji (⇧⌘,), Konfiguracja (⌘,)
            RigCommands()                             // menu Radio: radiostacje, połączenie, dziennik CAT
            WindowLayoutCommands()                    // menu Okno: karty i zapisane układy okien
        }

        // Raport dla testerów (Pomoc → Raport dla testerów…): ZIP z dziennikami i opisem problemu.
        Window(L("Raport dla testerów"), id: "testerreport") {
            TesterReportView()
        }
        .windowResizability(.contentMinSize)

        // Dziennik w osobnym oknie (np. na drugim monitorze). Zaznaczona łączność - do karty stacji.
        Window(L("Dziennik łączności"), id: "logbook") {
            LogbookWindowView { [services] qso in
                CallLookup.shared.request(qso.call, using: services.qrz, gridHint: services.logbook.mapGrid(for: qso))
            }
            .toolbar { ToolbarItem(placement: .primaryAction) { DockBackButton(key: DetachedMain.logKey, windowID: "logbook") } }
            .background(DockOnCloseWatcher(key: DetachedMain.logKey))
            .tabbableWindow(L("Dziennik łączności"), id: "logbook")
            .environmentObject(services.logbook)
            .environmentObject(services.qrz)
            .environmentObject(services.uploader)
        }

        // Osobne logi (Generic logbooks): oddzielne pliki łączności bez wysyłki do serwisów, eksport ADIF.
        Window(L("Osobne logi"), id: "sidelogs") {
            SideLogsView(qrz: services.qrz, logbook: services.logbook)
                .tabbableWindow(L("Osobne logi"), id: "sidelogs")
        }
        .defaultSize(width: 1050, height: 620)

        // Karta stacji (QRZ, mapa) w osobnym oknie - np. duża mapa na drugim monitorze.
        Window(L("Karta stacji"), id: "stationcard") {
            StationCardWindowView(logbook: services.logbook, qrz: services.qrz)
                .tabbableWindow(L("Karta stacji"), id: "stationcard")
        }
        .defaultSize(width: 520, height: 640)

        // Panele w osobnych oknach (Spoty, Bandmapa, Alerty, Propagacja, Widmo… - Konfiguracja → Program
        // albo przycisk w nagłówku panelu). Jedno okno na panel; ponowne otwarcie przenosi istniejące na wierzch.
        WindowGroup(L("Panel"), id: "panel", for: String.self) { $raw in
            PanelWindowView(item: SidebarItem(rawValue: raw ?? "") ?? .cluster)
                .environmentObject(services.logbook)
                .environmentObject(services.qrz)
                .environmentObject(services.uploader)
        }
        .defaultSize(width: 1100, height: 560)

        // Kto mnie odbiera: PSKReporter, Reverse Beacon Network - mapa i lista stacji.
        Window(L("Jak mnie słychać"), id: "heard") {
            HeardMeView()
                .tabbableWindow(L("Jak mnie słychać"), id: "heard")
        }
        .defaultSize(width: 1100, height: 680)

        Window(L("Pomiar SWR anteny"), id: "swr") {
            SWRSweepView()
                .tabbableWindow(L("Pomiar SWR anteny"), id: "swr")
        }
        .defaultSize(width: 1000, height: 600)

        Window(L("Radiostacje"), id: "rigs") {
            RigSettingsView(rig: services.rig)
                .tabbableWindow(L("Radiostacje"), id: "rigs")
        }
        .defaultSize(width: 900, height: 560)

        Window(L("Konfiguracja"), id: "config") {
            ConfigurationView()
                .tabbableWindow(L("Konfiguracja"), id: "config")
        }
        .defaultSize(width: 1251, height: 820)

        Window(L("Profil stacji"), id: "profile") {
            StationProfileView()
                .environmentObject(services.logbook)
                .environmentObject(services.qrz)
                .environmentObject(services.uploader)
        }
        .windowResizability(.contentSize)

        Window(L("Dziennik CAT"), id: "catlog") {
            CATLogView(log: services.rig.logModel)
                .padding(12)
                .frame(minWidth: 640, minHeight: 360)
                .tabbableWindow(L("Dziennik CAT"), id: "catlog")
        }
        .defaultSize(width: 760, height: 520)
    }

    /// Pierwsze uruchomienie na Macu z FT710Control: znak, lokator, profil stacji, klaster, alerty, ustawienia
    /// serwisów (bez haseł - te są w pęku kluczy i trzeba je wpisać ponownie) przechodzą do QSO Studio.
    /// Pierwsze uruchomienie QSO Studio: kopia katalogu danych (dziennik, zawody, pomiary SWR, cty.dat)
    /// z MacLoggera - wcześniejszej nazwy programu - a gdy go nie ma, z FT710Control. Stare katalogi zostają.
    nonisolated static func migrateDataDirectory() {
        let fm = FileManager.default
        let support = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = support.appendingPathComponent("QSO Studio", isDirectory: true)
        guard !fm.fileExists(atPath: dir.path) else { return }
        for name in ["MacLogger", "FT710Control"] {
            let legacy = support.appendingPathComponent(name, isDirectory: true)
            if fm.fileExists(atPath: legacy.path), (try? fm.copyItem(at: legacy, to: dir)) != nil { return }
        }
    }

    /// Pierwsze uruchomienie: ustawienia z MacLoggera (radiostacje, układ, serwisy), a brakujące - z FT710Control.
    /// Hasła są w pęku kluczy - KeychainVault przenosi je przy pierwszym odczycie.
    private static func migrateLegacySettings() {
        let defaults = UserDefaults.standard
        let marker = "migratedLegacySettings"
        guard !defaults.bool(forKey: marker) else { return }
        for domain in ["com.maclogger.app", "MacLogger", "com.ft710control.app", "FT710Control"] {
            guard let legacy = defaults.persistentDomain(forName: domain) else { continue }
            for (key, value) in legacy where defaults.object(forKey: key) == nil && !Self.skippedKeys.contains(key) {
                defaults.set(value, forKey: key)
            }
        }
        defaults.set(true, forKey: marker)
    }

    /// Ustawienia, których nie przenosimy (sterowanie FT-710, układ okna, język menu systemowego).
    private static let skippedKeys: Set<String> = ["catPort", "catBaud", "catAutoConnect", "AppleLanguages",
                                                   "NSWindow Frame main", "config.section",
                                                   "migratedFromFT710Control", "migratedLegacySettings"]
}

/// Menu „Radio”.
struct RigCommands: Commands {
    @AppStorage(AppLanguage.storageKey) private var languageCode = AppLanguage.current.rawValue
    @Environment(\.openWindow) private var openWindow

    var body: some Commands {
        CommandMenu(L("Radio")) {
            Button(L("Radiostacje…")) { openWindow(id: "rigs") }
                .keyboardShortcut("r", modifiers: [.command, .option])
            Button(L("Połącz / rozłącz radio")) {
                Task { @MainActor in
                    let rig = AppServices.shared.rig
                    if rig.isConnected || rig.isConnecting { rig.userDisconnect() } else { rig.connect() }
                }
            }
            .keyboardShortcut("k", modifiers: [.command, .option])
            Divider()
            Button(L("Jak mnie słychać…")) { openWindow(id: "heard") }
                .keyboardShortcut("h", modifiers: [.command, .option])
            Button(L("Pomiar SWR anteny…")) { openWindow(id: "swr") }
                .keyboardShortcut("s", modifiers: [.command, .option])
            Button(L("Dziennik CAT")) { openWindow(id: "catlog") }
            Button(L("Dziennik w osobnym oknie")) { openWindow(id: "logbook") }
                .keyboardShortcut("l", modifiers: [.command, .option])
            Button(L("Karta stacji w osobnym oknie")) {
                UserDefaults.standard.set(true, forKey: DetachedMain.cardKey)
                openWindow(id: "stationcard")
            }
        }
        CommandGroup(after: .help) {
            Divider()
            Button(L("Raport dla testerów…")) { openWindow(id: "testerreport") }
            Button(L("Pokaż dzienniki programu")) {
                AppLog.flush()
                NSWorkspace.shared.activateFileViewerSelecting([AppLog.app.url])
            }
        }
    }
}
