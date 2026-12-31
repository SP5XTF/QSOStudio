import Foundation
import SwiftUI

/// Aktywne radio programu: lista zapisanych radiostacji, połączenie z wybraną, odczyt częstotliwości i trybu,
/// strojenie z DX Cluster i POTA. Bez połączenia program działa „ręcznie”: częstotliwość i tryb ustawia się
/// na pasku radia (albo kliknięciem spotu) i trafiają do dziennika tak samo jak z radia.
///
/// Dla zgodności z modułami dziennika, klastra i POTA: `activeFreq`, `modeCode` (kod trybu jak w Yaesu MD),
/// `isConnected`, `tune(hz:mode:)`.
@MainActor
final class RigController: ObservableObject {
    // MARK: Profile

    @Published var profiles: [RigProfile] = [] { didSet { saveProfiles() } }
    @Published var selectedID: UUID? {
        didSet { UserDefaults.standard.set(selectedID?.uuidString, forKey: Self.selectedKey) }
    }
    @Published var autoConnect = UserDefaults.standard.object(forKey: "rigAutoConnect") as? Bool ?? true {
        didSet {
            UserDefaults.standard.set(autoConnect, forKey: "rigAutoConnect")
            guard !autoConnect else { return }
            stopAutoConnect()
            if linkFailures > 0, !isConnected, !isConnecting { status = L("Bez radia - praca ręczna") }
            resetRetry()
        }
    }
    @Published private(set) var ports: [String] = SerialPort.availablePorts()

    var selectedProfile: RigProfile? { profiles.first { $0.id == selectedID } }

    // MARK: Stan

    @Published private(set) var isConnected = false {
        didSet {
            refreshModeCode()
            if isConnected != oldValue {
                AppLog.info("Radio", isConnected ? "połączone: \(selectedProfile?.name ?? "?") (\(selectedProfile?.model ?? ""))" : "rozłączone")
            }
        }
    }
    /// Port albo połączenie sieciowe jest otwarte, ale radio jeszcze nic nie odpowiedziało (np. jest wyłączone).
    /// Program działa wtedy ręcznie; `isConnected` dopiero po pierwszym odczycie częstotliwości albo trybu.
    @Published private(set) var isConnecting = false
    @Published private(set) var status = L("Bez radia - praca ręczna") {
        didSet { if status != oldValue, !quietStatus { AppLog.info("Radio", status) } }
    }
    /// Kolejne nieudane próby zmieniają tylko napis na pasku - w dzienniku zostaje pierwsza.
    private var quietStatus = false
    @Published private(set) var rigFreq = 0
    @Published private(set) var rigMode: RigMode? { didSet { refreshModeCode(); filter.modeChanged(rigMode) } }
    /// WIDTH i SHIFT radia (FT-710).
    let filter = RigFilterControl()
    /// Częstotliwość i tryb bez połączenia z radiem (zapamiętywane).
    @Published var manualFreq = UserDefaults.standard.integer(forKey: "manualFreq") {
        didSet { UserDefaults.standard.set(manualFreq, forKey: "manualFreq") }
    }
    @Published var manualMode = RigMode(rawValue: UserDefaults.standard.string(forKey: "manualMode") ?? "") ?? .usb {
        didSet { UserDefaults.standard.set(manualMode.rawValue, forKey: "manualMode"); refreshModeCode() }
    }
    let logModel = CATLogModel()

    /// Częstotliwość pracy: z radia albo ustawiona ręcznie. Połączone radio, które jeszcze nic nie podało, daje 0 -
    /// nie pokazujemy wtedy częstotliwości ręcznej, bo wyglądałaby na odczyt z radia.
    var activeFreq: Int { isConnected ? rigFreq : manualFreq }
    /// Połączone, ale bez odczytu częstotliwości (radio nie odpowiada albo zły adres / prędkość).
    var awaitingRadio: Bool { isConnected && rigFreq == 0 }
    var activeMode: RigMode? { isConnected ? rigMode : manualMode }
    /// Kod trybu (jak Yaesu MD) - dla dziennika (LogModePreset.forRadio), klastra, POTA, RTTY i zawodów.
    /// Publikowany ($modeCode), bo moduły reagują na zmianę trybu w radiu.
    @Published private(set) var modeCode = ""

    private func refreshModeCode() {
        let code = activeMode?.rawValue ?? ""
        if code != modeCode { modeCode = code }
    }
    /// Nazwa radia do dziennika (pole ADIF MY_RIG).
    var rigName: String { isConnected ? (selectedProfile?.model ?? "") : "" }
    var modeName: String { activeMode?.label ?? "—" }
    /// Port CAT aktywnego radia i porty systemu (wybór portu klucza CW).
    var selectedPort: String { selectedProfile?.port ?? "" }
    /// Częstotliwość pracy (nazwa z FT710Control - moduły SSTV, FT8).
    var freqA: Int { activeFreq }

    // MARK: Nadawanie

    /// Radio nadaje: PTT z programu albo stan zgłoszony przez radio (Yaesu, Icom, rigctld).
    @Published private(set) var transmitting = false { didSet { if transmitting != oldValue { AppLog.info("PTT", transmitting ? "nadawanie" : "odbiór") } } }
    /// Maksymalny czas jednego nadawania; potem program sam zwalnia PTT (zabezpieczenie przed „zawieszonym” PTT).
    @Published var txTimeout: TimeInterval = UserDefaults.standard.object(forKey: "txTimeout") as? Double ?? 180 {
        didSet { UserDefaults.standard.set(txTimeout, forKey: "txTimeout") }
    }
    /// Zwiększany przy każdym zadziałaniu limitu - okno blokuje wtedy PTT do puszczenia przycisku.
    @Published private(set) var txTimeoutCount = 0
    private var txWatchdog: Task<Void, Never>?
    /// Czy wolno nadawać (`TXLock`) - korzystają z tego też panele w osobnych oknach i pomiar SWR. Bez zabezpieczenia
    /// zawsze tak; z nim ustawia to przełącznik „Odblokuj TX” w oknie głównym.
    @Published var txArmed = !TXLock.enabled

    // MARK: Mierniki i ustawienia nadajnika

    /// Mierniki (S-metr, moc, SWR) - w osobnym obiekcie: odświeżają się 4× na sekundę i nie mogą
    /// przebudowywać całego okna (obserwuje je tylko wskaźnik przy częstotliwości).
    let meters = RigMeters()
    var meterSWR: Double { meters.swr }
    var meterWatts: Double { meters.watts }
    var meterRaw: String { meters.raw }
    var hasPowerMeter: Bool { isConnected && (driver?.hasPowerMeter ?? false) }
    /// Moc nadajnika (W) i tuner - odczytywane co kilka sekund (nil - radio nie podało).
    @Published private(set) var powerSetting: Int?
    @Published private(set) var tunerOn: Bool?
    /// VFO i odbiornik wybrane z programu (radio zwykle ich nie podaje - stan lokalny).
    @Published private(set) var vfo: RigVFO = .a
    @Published private(set) var mainReceiver = true
    /// Przytrzymanie szczytu S-metra: sekundy (0 - wyłączone, -1 - do naciśnięcia PTT, np. sesje RGR).
    @Published var peakHold: Double = UserDefaults.standard.object(forKey: "meter.peakHold") as? Double ?? 2 {
        didSet { UserDefaults.standard.set(peakHold, forKey: "meter.peakHold"); if peakHold == 0 { meters.peakDB = nil } }
    }
    private var peakAt = Date.distantPast
    private var pollCycle = 0
    private var localTXChange = Date.distantPast
    /// Zwolnienie PTT niepotwierdzone jeszcze przez radio: chwila wysłania RX i czy radio po niej nadal zgłasza nadawanie.
    private var releaseSentAt: Date?
    private var releaseStillTX = false
    private var releaseTask: Task<Void, Never>?
    /// Odpowiedzi na `query` (komendy tekstowe Yaesu/Kenwood/Elecraft).
    private struct QueryWaiter {
        let id: UUID
        let prefix: String
        let continuation: CheckedContinuation<String?, Never>
    }
    private var queryWaiters: [QueryWaiter] = []

    /// Klucz CW radia (nadawanie tekstu CW bez linii DTR/RTS).
    var cwKeyer: RigCWKeyer { isConnected ? (driver?.cwKeyer ?? .none) : .none }
    /// Czy to FT-710 (tryb klucza przez pamięć KM i sprawdzanie menu EX radia).
    var isFT710: Bool { isConnected && selectedProfile?.proto == .yaesu && selectedProfile?.model.contains("FT-710") == true }
    /// Czy radio odpowiada na komendy tekstowe (send/query).
    var supportsTextCommands: Bool {
        guard let proto = selectedProfile?.proto else { return false }
        return isConnected && [.yaesu, .kenwood, .elecraft].contains(proto)
    }

    private var driver: RigDriver? {
        didSet { if driver !== oldValue { driverChange &+= 1; filter.reset() } }
    }
    /// Zmienia się przy każdej zmianie sterownika aktywnego radia (połączenie, rozłączenie, przełączenie radia) -
    /// skop RF przełącza wtedy źródło danych.
    @Published private(set) var driverChange = 0
    /// Aktywne radio Icom połączone przez CI-V (źródło skopu IC-7300 / IC-7300MK2 / IC-705…).
    var activeIcomDriver: IcomDriver? { driver as? IcomDriver }
    private var pollTask: Task<Void, Never>?
    private var autoConnectTask: Task<Void, Never>?
    /// Nieudane próby aktywnego radia z rzędu i najwcześniejsza następna. Kasowane po odczycie z radia,
    /// po „Połącz” i po zmianie radia.
    private var linkFailures = 0
    private var nextAttempt = Date.distantPast
    private var lastRX = Date.distantPast
    private var connectedAt = Date.distantPast
    private var localFreqChange = Date.distantPast
    private var localModeChange = Date.distantPast

    private static let profilesKey = "rigProfiles"
    private static let selectedKey = "rigSelected"

    init() {
        if let data = UserDefaults.standard.data(forKey: Self.profilesKey),
           let saved = try? JSONDecoder().decode([RigProfile].self, from: data) {
            profiles = saved
        }
        let savedID = UserDefaults.standard.string(forKey: Self.selectedKey).flatMap(UUID.init(uuidString:))
        selectedID = profiles.contains { $0.id == savedID } ? savedID : profiles.first?.id
        if manualFreq <= 0 { manualFreq = 14_200_000 }
        modeCode = manualMode.rawValue                          // obserwatory w init nie działają
        filter.send = { [weak self] code, shift in
            guard let self, self.isConnected, !self.transmitting else { return }
            self.driver?.setFilter(code: code, shift: shift)
        }
    }

    private func saveProfiles() {
        if let data = try? JSONEncoder().encode(profiles) {
            UserDefaults.standard.set(data, forKey: Self.profilesKey)
        }
    }

    // MARK: Zarządzanie listą radiostacji

    func add(_ profile: RigProfile) {
        profiles.append(profile)
        if selectedID == nil { selectedID = profile.id }
    }

    func update(_ profile: RigProfile) {
        guard let index = profiles.firstIndex(where: { $0.id == profile.id }) else { return }
        closeStandby(profile.id)                              // połączenie w tle odtworzy się z nowymi ustawieniami
        noDataLearned.remove(profile.id.uuidString)           // po zmianie ustawień wykrywamy tryb DATA od nowa
        let reconnect = selectedID == profile.id && (isConnected || isConnecting || autoConnectTask != nil)
        if reconnect { disconnect() }
        profiles[index] = profile
        if reconnect { connect() }
    }

    func remove(_ id: UUID) {
        closeStandby(id)
        if selectedID == id { disconnect() }
        profiles.removeAll { $0.id == id }
        if selectedID == id { selectedID = profiles.first?.id }
    }

    /// Zmiana radia: rozłącz poprzednie, połącz nowe (jeśli poprzednie było połączone).
    func select(_ id: UUID?) {
        guard id != selectedID else { return }
        let wasConnected = isConnected || isConnecting
        stopAutoConnect()                                     // ponawianie dotyczyło poprzedniego radia
        resetRetry()
        if multiRadio, isConnected, let current = driver, let currentID = selectedID {
            park(current, id: currentID)                      // kilka radiostacji: poprzednie zostaje połączone
        } else {
            disconnect()
        }
        selectedID = id
        if multiRadio, let id, let parked = standby.removeValue(forKey: id) {
            activate(parked)                                  // przełączenie bez ponownego łączenia
            return
        }
        guard let profile = selectedProfile else {
            status = L("Bez radia - praca ręczna")            // stary komunikat (np. rigctld) nie zostaje
            return
        }
        status = L("Wybrano {1} - kliknij Połącz", profile.name)
        if wasConnected || autoConnect { startAutoConnect() }
    }

    func refreshPorts() {
        let current = SerialPort.availablePorts()
        if current != ports { ports = current }
    }

    // MARK: Połączenie

    /// „Połącz”: próba od razu, bez czekania na kolejną z ponawiania.
    func connect() {
        guard !isConnected, selectedProfile != nil else { return }
        stopAutoConnect()
        resetRetry()
        if isConnecting { closeLink() }
        standbyRetry.removeAll()                              // Połącz: radia w tle próbujemy od razu
        openLink()
    }

    private func resetRetry() {
        linkFailures = 0
        nextAttempt = .distantPast
    }

    /// Otwiera port albo połączenie sieciowe. Radio jest połączone dopiero po pierwszym odczycie (`apply`).
    private func openLink() {
        guard !isConnected, !isConnecting, let profile = selectedProfile else { return }
        if profile.proto.usesSerial && profile.port.isEmpty {
            status = L("Wybierz port szeregowy radia ({1})", profile.name)
            return
        }
        multiActive = true
        let driver = Self.makeDriver(profile)
        wireActive(driver)
        do {
            try driver.open()
        } catch {
            linkFailed(error.localizedDescription)
            return
        }
        self.driver = driver
        rigFreq = 0
        rigMode = nil
        connectedAt = Date()
        lastRX = .distantPast
        isConnecting = true
        if linkFailures == 0 {                                // ponawianie: bez wpisu i migania napisu
            status = L("Łączenie z {1}…", profile.name)
            appendLog(L("! połączenie: {1} ({2})", profile.name, profile.proto.usesSerial ? "\(profile.port), \(profile.baud)"
                                                                                           : "\(profile.host):\(profile.tcpPort)"))
        }
        startStandbyMaintenance()
        startPolling()
    }

    /// Wywołania zwrotne sterownika aktywnego radia. Spóźniony błąd zamkniętego sterownika nie rusza nowego połączenia.
    private func wireActive(_ d: RigDriver) {
        d.onReading = { [weak self, weak d] reading in
            guard let self, let d, self.driver === d else { return }
            self.apply(reading)
        }
        d.onLog = { [weak self] line in self?.appendLog(line) }
        d.onToken = { [weak self] token in self?.resolveQuery(token) }
        d.onFailure = { [weak self, weak d] message in
            guard let self, let d, self.driver === d else { return }
            self.linkFailed(message)
        }
    }

    /// Połączenie zerwane albo nieudane: następna próba po 5, 10, 20, 40, 80, 120 s.
    private func linkFailed(_ message: String) {
        if isConnected { disconnect() } else { closeLink() }
        linkFailures += 1
        guard autoConnect else {
            status = message
            return
        }
        let delay = Self.standbyRetryDelay(failures: linkFailures)
        nextAttempt = Date().addingTimeInterval(delay)
        quietStatus = linkFailures > 1
        status = L("Radio nie odpowiada - następna próba za {1} s ({2})", Int(delay), message)
        quietStatus = false
        if linkFailures == 1 { appendLog("! " + status) }
        startAutoConnect()
    }

    /// Zamyka połączenie, na którym radio jeszcze nic nie odpowiedziało.
    private func closeLink() {
        pollTask?.cancel()
        pollTask = nil
        driver?.close()
        driver = nil
        if isConnecting { isConnecting = false }
    }

    static func makeDriver(_ profile: RigProfile) -> RigDriver {
        switch profile.proto {
        case .yaesu: return YaesuDriver(profile: profile)
        case .yaesuBinary: return YaesuBinaryDriver(profile: profile)
        case .hamlib: return HamlibDriver(profile: profile)
        case .kenwood, .elecraft: return KenwoodDriver(profile: profile)
        case .icom: return IcomDriver(profile: profile)
        case .rigctld: return RigctldDriver(profile: profile)
        }
    }

    func disconnect() {
        endReleaseCheck()
        if isConnected, let driver { sendPTT(false, driver) } // zawsze zwolnij nadawanie przed zamknięciem portu
        PTTLinePort.shared.releaseAll()
        txWatchdog?.cancel()
        txWatchdog = nil
        transmitting = false
        powerSetting = nil
        tunerOn = nil
        meters.reset()
        for waiter in queryWaiters { waiter.continuation.resume(returning: nil) }
        queryWaiters.removeAll()
        let wasConnecting = isConnecting
        closeLink()
        guard isConnected else {
            if wasConnecting { status = L("Rozłączony - praca ręczna") }
            return
        }
        isConnected = false
        // ostatnia częstotliwość z radia zostaje jako ręczna - formularz dziennika jej nie gubi
        if rigFreq > 0 { manualFreq = rigFreq }
        if let rigMode { manualMode = rigMode }
        status = L("Rozłączony - praca ręczna")
    }

    /// Ręczne rozłączenie - bez ponownych prób łączenia.
    func userDisconnect() {
        stopAutoConnect()
        resetRetry()
        disconnect()
        multiActive = false                                   // „Rozłącz” rozłącza też radia w tle
        for id in Array(standby.keys) { closeStandby(id) }
    }

    /// Łączenie przy starcie i ponawianie: co 5 s, gdy port szeregowy jeszcze nie istnieje, a po nieudanym
    /// połączeniu coraz rzadziej (`linkFailed`).
    func startAutoConnect() {
        guard autoConnect, autoConnectTask == nil, !isConnected, !isConnecting, selectedProfile != nil else { return }
        autoConnectTask = Task { [weak self] in
            while let self, !Task.isCancelled, self.autoConnect, !self.isConnected, !self.isConnecting {
                let wait = self.nextAttempt.timeIntervalSinceNow
                if wait > 0 {
                    try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000))
                    continue
                }
                self.refreshPorts()
                if let profile = self.selectedProfile, !profile.proto.usesSerial || self.ports.contains(profile.port) {
                    self.openLink()
                    if self.isConnecting || self.nextAttempt > Date() { continue }
                } else if let profile = self.selectedProfile {
                    self.status = L("Czekam na radio {1} (port {2})…", profile.name, profile.port)
                }
                try? await Task.sleep(nanoseconds: 5_000_000_000)
            }
            if !Task.isCancelled { self?.autoConnectTask = nil }   // przerwane - pole należy już do nowego zadania
        }
    }

    func stopAutoConnect() {
        autoConnectTask?.cancel()
        autoConnectTask = nil
    }

    private func startPolling() {
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self, self.isConnected || self.isConnecting else { return }
                self.pollCycle += 1
                self.driver?.poll(meters: self.transmitting, slow: self.pollCycle % 16 == 2)
                let silence = Date().timeIntervalSince(self.lastRX)
                if Date().timeIntervalSince(self.connectedAt) > 3, silence > 3 {
                    let message = L("Brak odpowiedzi radia - sprawdź port, prędkość i ustawienia CAT")
                    if self.status != message { self.status = message }
                }
                try? await Task.sleep(nanoseconds: 250_000_000)
            }
        }
    }

    private func apply(_ reading: RigReading) {
        // prośba o DATA-U, a radio po chwili nadal w USB/LSB: radio nie ma trybu DATA - odtąd cyfrowe w USB
        if let asked = dataModeRequestedAt, let mode = reading.mode {
            let elapsed = Date().timeIntervalSince(asked)
            if mode == .dataU || mode == .dataL || elapsed > 4 {
                dataModeRequestedAt = nil
            } else if elapsed > 2.5, mode == .usb || mode == .lsb, let profile = selectedProfile {
                dataModeRequestedAt = nil
                // radia, które na pewno mają DATA (Icomy z 1A 06 / 26, Kenwood, Elecraft z komendą DATA): nie
                // zapamiętujemy „bez DATA” - to zwykle chwilowy problem z komendą, a zapamiętanie przełączało potem
                // FT8 i wybór DATA-U w oknie głównym na stałe w USB (IC-7300)
                // bez zapamiętywania „radio bez DATA”: jedna nieudana próba (np. chwilowo zajęty CAT) przełączała
                // potem na stałe FT8 i przyciski pasm w USB. Radia bez DATA rozpoznaje profil (opcja Tryby DATA).
                appendLog(L("! {1} nie przeszło w DATA-U - sprawdź odpowiedzi radia w Dzienniku CAT", profile.name))
            }
        }
        if isConnecting {
            // sama odpowiedź serwera rigctld (błąd, stan PTT) to jeszcze nie radio
            guard (reading.freqHz ?? 0) > 0 || reading.mode != nil else { return }
            resetRetry()
            if let hz = reading.freqHz { rigFreq = hz }
            rigMode = reading.mode
            isConnecting = false
            isConnected = true
        }
        guard isConnected else { return }
        if lastRX == .distantPast || Date().timeIntervalSince(lastRX) > 3 {
            status = L("Połączono: {1}", selectedProfile?.name ?? "")
        }
        lastRX = Date()
        if let pending = pendingTune {                        // strojenie czekało na połączenie z innym radiem
            pendingTune = nil
            tune(hz: pending.hz, mode: pending.mode)
            return
        }
        if let r = pendingRepeater {                          // przemiennik czekał na połączenie z innym radiem
            pendingRepeater = nil
            tuneRepeater(output: r.output, input: r.input, tone: r.tone, mode: r.mode, listenOnly: r.listenOnly)
            return
        }
        // odczyt wysłany przed lokalną zmianą nie może cofnąć wyświetlacza
        // Icom: kolejka CI-V (jedna ramka naraz, przy skopie łącze pełne widma) - odpowiedzi dłużej w drodze
        let freqHold = selectedProfile?.proto == .icom ? 1.6 : 1.0
        if let hz = reading.freqHz, hz > 0, Date().timeIntervalSince(localFreqChange) > freqHold, hz != rigFreq { rigFreq = hz }
        if let mode = reading.mode, Date().timeIntervalSince(localModeChange) > 1.5, mode != rigMode { rigMode = mode }
        if let info = reading.info { appendLog("← " + info) }
        if let swr = reading.swr, swr != meters.swr { meters.swr = swr }
        if let watts = reading.watts, watts != meters.watts { meters.watts = watts }
        if let alc = reading.alc, alc != meters.alc { meters.alc = alc }
        if let db = reading.signalDB, !transmitting {
            if db != meters.signalDB { meters.signalDB = db }
            updatePeak(db)
        }
        if let raw = reading.raw {
            meters.raw = meters.raw.split(separator: "·").map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.hasPrefix(raw.split(separator: " ").first.map(String.init) ?? raw) }
                .appending(raw).joined(separator: " · ")
        }
        if reading.filterCode != nil || reading.ifShift != nil { filter.reading(code: reading.filterCode, shift: reading.ifShift) }
        if let power = reading.powerSetting, power != powerSetting { powerSetting = power }
        if let tuner = reading.tunerOn, tuner != tunerOn { tunerOn = tuner }
        if let tx = reading.transmitting, let sent = releaseSentAt {
            if tx { releaseStillTX = true } else if Date().timeIntervalSince(sent) > 0.25 { endReleaseCheck() }
        }
        // stan nadawania z radia - nie zaraz po własnym PTT (radio przełącza się z opóźnieniem)
        if let tx = reading.transmitting, Date().timeIntervalSince(localTXChange) > 1.0, tx != transmitting {
            transmitting = tx
            if !tx { txWatchdog?.cancel(); txWatchdog = nil; meters.watts = 0 }
            if tx, peakHold < 0 { meters.peakDB = nil }            // „do PTT”: nadawanie z mikrofonu radia też kasuje
        }
    }

    // MARK: PTT i komendy

    /// PTT przez CAT. Każde nadawanie ma limit czasu (txTimeout) - po nim program sam wysyła RX.
    func ptt(_ on: Bool) {
        guard isConnected, let driver else { return }
        sendPTT(on, driver)
        transmitting = on
        if !on { meters.watts = 0 }
        localTXChange = Date()
        txWatchdog?.cancel()
        txWatchdog = nil
        guard on else {
            confirmRelease()
            return
        }
        endReleaseCheck()
        if peakHold < 0 { meters.peakDB = nil }               // przytrzymanie „do PTT” - nowa runda
        meters.swr = 0
        meters.watts = 0
        meters.raw = ""
        let limit = txTimeout
        txWatchdog = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(limit * 1_000_000_000))
            guard !Task.isCancelled, let self, self.transmitting else { return }
            if let driver = self.driver { self.sendPTT(false, driver) }
            self.driver?.stopMorse()
            self.transmitting = false
            self.confirmRelease()
            self.status = L("Limit czasu nadawania ({1} s) - nadawanie zakończone", Int(limit))
            self.appendLog(L("! limit czasu nadawania, PTT zwolnione"))
            self.txTimeoutCount += 1
        }
    }

    /// Radio może zgubić komendę RX (kolizja z odpytywaniem, zakłócenia na USB) i nadawać dalej, choć program uważa
    /// nadawanie za zakończone. Dopóki radio samo zgłasza nadawanie po naszym zwolnieniu PTT, RX jest powtarzane:
    /// co 0,5 s, a po 10 próbach co 2 s. Pierwszy odczyt „odbiór” kończy sprawdzanie, więc PTT z mikrofonu radia
    /// naciśnięte później nie jest ruszane. Radio, które nie podaje stanu nadawania, nie dostaje powtórek.
    private func confirmRelease() {
        endReleaseCheck()
        releaseSentAt = Date()
        releaseTask = Task { @MainActor [weak self] in
            var attempts = 0
            while attempts < 60 {
                try? await Task.sleep(nanoseconds: attempts < 10 ? 500_000_000 : 2_000_000_000)
                guard !Task.isCancelled, let self, self.releaseSentAt != nil, let driver = self.driver else { return }
                guard self.releaseStillTX else {
                    if attempts == 0 { attempts = 1 }          // brak odczytu stanu - czekamy na niego
                    if Date().timeIntervalSince(self.releaseSentAt ?? Date()) > 5 { self.endReleaseCheck(); return }
                    continue
                }
                attempts += 1
                self.releaseStillTX = false                    // następna próba tylko po nowym odczycie „nadaje”
                self.releaseSentAt = Date()
                if attempts <= 2 { AppLog.warn("PTT", "radio nadal nadaje po zwolnieniu PTT - powtarzam RX") }
                if attempts == 10 {
                    AppLog.error("PTT", "radio nadal nadaje mimo 10 prób zwolnienia PTT")
                    self.status = L("Radio nadal nadaje mimo zwolnienia PTT - przełącz je na odbiór ręcznie")
                }
                self.sendPTT(false, driver)
            }
            self?.endReleaseCheck()
        }
    }

    private func endReleaseCheck() {
        releaseTask?.cancel()
        releaseTask = nil
        releaseSentAt = nil
        releaseStillTX = false
    }

    /// PTT komendą CAT albo linią DTR/RTS (profil radia: PTT przez linię). Linia na porcie CAT - przez otwarty
    /// port sterownika (drugi raz go nie otworzymy: jest na wyłączność); osobny port - PTTLinePort.
    private func sendPTT(_ on: Bool, _ driver: RigDriver) {
        guard let profile = selectedProfile, profile.usesLinePTT, let line = profile.pttLine else {
            driver.ptt(on)
            return
        }
        let rts = line == "RTS"
        let path = profile.linePTTPort
        var problem: String?
        if path == profile.port {
            if let serial = driver as? SerialRigDriver {
                if !serial.port.setLine(rts: rts, on: on) { problem = L("PTT: linia {1} na {2} nie przełącza się", line, path) }
            } else {
                problem = L("PTT: linia portu CAT działa tylko przy wbudowanych sterownikach - przy Hamlib / rigctld wybierz osobny port linii")
            }
        } else {
            problem = PTTLinePort.shared.set(path: path, rts: rts, on: on)
        }
        if let problem, on {
            appendLog("! " + problem)
            status = problem
        }
        appendLog(on ? "→ PTT \(line) ON (\(path))" : "→ PTT \(line) OFF")
    }

    /// Surowa komenda tekstowa (Yaesu/Kenwood/Elecraft) - np. ustawienia klucza CW.
    func send(_ command: String) {
        guard supportsTextCommands else { return }
        driver?.sendRaw(command)
    }

    /// Komenda odczytu i oczekiwanie na odpowiedź zaczynającą się od `prefix` (bez średnika).
    /// nil - brak odpowiedzi w czasie `timeout`, radio odrzuciło komendę albo protokół nie jest tekstowy.
    func query(_ command: String, expect prefix: String, timeout: Double = 1.0) async -> String? {
        guard supportsTextCommands, let driver else { return nil }
        return await withCheckedContinuation { continuation in
            let id = UUID()
            queryWaiters.append(QueryWaiter(id: id, prefix: prefix, continuation: continuation))
            driver.sendRaw(command)
            Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: UInt64(timeout * 1_000_000_000))
                guard let self, let index = self.queryWaiters.firstIndex(where: { $0.id == id }) else { return }
                self.queryWaiters.remove(at: index).continuation.resume(returning: nil)
            }
        }
    }

    private func resolveQuery(_ token: String) {
        if let index = queryWaiters.firstIndex(where: { token.hasPrefix($0.prefix) }) {
            queryWaiters.remove(at: index).continuation.resume(returning: token)
        }
    }

    /// Szczyt S-metra jak w analogowych miernikach: nowe maksimum od razu, po czasie przytrzymania wskazówka
    /// opada płynnie (ok. 1 stopień S na 0,3 s) do bieżącego sygnału. Wcześniej po przytrzymaniu przeskakiwała
    /// od razu na bieżący odczyt i przy zmiennym sygnale „wariowała” w górę i w dół.
    private func updatePeak(_ db: Double) {
        guard peakHold != 0 else { return }
        let now = Date()
        defer { peakLastUpdate = now }
        guard let peak = meters.peakDB, db < peak else {
            if meters.peakDB != db { meters.peakDB = db }
            peakAt = now
            return
        }
        guard peakHold > 0, now.timeIntervalSince(peakAt) > peakHold else { return }   // jeszcze przytrzymanie
        let elapsed = min(now.timeIntervalSince(peakLastUpdate), 1.0)
        let lowered = max(db, peak - Self.peakDecayDBPerSecond * elapsed)
        // drobne zmiany (< 0,5 dB) pomijamy - mniej przerysowań, wskazówka nie drga
        if peak - lowered >= 0.5 || lowered == db { meters.peakDB = lowered }
    }

    private var peakLastUpdate = Date.distantPast
    /// Opadanie szczytu po przytrzymaniu: 20 dB/s (≈ 1 stopień S co 0,3 s).
    private static let peakDecayDBPerSecond = 20.0

    func selectVFO(_ vfo: RigVFO) {
        guard isConnected else { return }
        driver?.selectVFO(vfo)
        self.vfo = vfo
    }

    func selectReceiver(main: Bool) {
        guard isConnected else { return }
        driver?.selectReceiver(main: main)
        mainReceiver = main
    }

    /// Pasmo z SUB na MAIN i odwrotnie (np. IC-9700: nadawanie na 70 cm, gdy 70 cm jest na dole).
    func exchangeReceivers() {
        guard isConnected else { return }
        driver?.exchangeReceivers()
        appendLog(L("! zamiana MAIN ⇄ SUB"))
    }

    func startTune() {
        guard isConnected else { return }
        driver?.startTune()
        appendLog(L("! strojenie tunera"))
    }

    /// Moc nadajnika (W) i tuner antenowy.
    func setPower(_ watts: Int) {
        guard isConnected else { return }
        driver?.setPower(watts)
        powerSetting = watts
    }

    func setTuner(_ on: Bool) {
        guard isConnected else { return }
        driver?.setTuner(on)
        tunerOn = on
    }

    /// Klucz CW radia: kawałek tekstu, prędkość, natychmiastowe zatrzymanie.
    func sendMorse(_ text: String) {
        endReleaseCheck()                                      // klucz radia zaczyna nowe nadawanie
        driver?.sendMorse(text)
    }
    func setKeyerSpeed(_ wpm: Int) { driver?.setKeyerSpeed(wpm) }
    func stopMorse() { driver?.stopMorse() }

    // MARK: Strojenie

    func setFrequency(_ hz: Int) {
        guard hz > 0 else { return }
        if routeToRadio(hz: hz, mode: nil) { return }
        if isConnected, let driver, let profile = selectedProfile {
            guard profile.covers(hz) else {
                status = L("{1} poza zakresem radia {2} ({3})", formatFrequency(hz), profile.name, profile.rangeLabel)
                return
            }
            driver.setFrequency(hz)
            rigFreq = hz
            localFreqChange = Date()
        } else {
            manualFreq = hz
        }
    }

    /// Zmiana trybu kodem jak Yaesu MD ("3" CW-U, "8" DATA-L, "C" DATA-U…) - moduły FT8, RTTY, PSK, CW.
    func setMode(_ code: String) {
        if let mode = RigMode(rawValue: code) { setMode(mode) }
    }

    func setMode(_ mode: RigMode) {
        // radio bez trybu DATA (IC-706MKIIG, TS-480, FT-817…): cyfrowe po prostu w USB / LSB
        var mode = mode
        if !selectedHasDataMode {
            if mode == .dataU { mode = .usb } else if mode == .dataL { mode = .lsb }
        } else if mode == .dataU || mode == .dataL {
            dataModeRequestedAt = Date()                      // sprawdzimy, czy radio naprawdę przeszło w DATA
        }
        if isConnected, let driver {
            driver.setMode(mode, hz: activeFreq)
            rigMode = mode
            localModeChange = Date()
        } else {
            manualMode = mode
        }
    }

    /// Szeroki filtr odbioru dla FT8/FT4. Z opóźnieniem: po zmianie pasma tryb jest wysyłany drugi raz po 0,35 s,
    /// a szerokość dotyczy trybu, w którym radio jest w chwili odebrania komendy. Szerokości wybranej suwakiem WIDTH nie rusza.
    func widenDataFilter() {
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 700_000_000)
            guard let self, self.isConnected, self.activeMode == .dataU, !self.transmitting,
                  !self.filter.userDataWidth else { return }
            self.driver?.setWideDataFilter()
        }
    }

    /// Strojenie z trybem (spot klastra, POTA, przycisk pasma): najpierw tryb, potem częstotliwość - wiele radiostacji
    /// przy zmianie trybu przesuwa VFO (np. o ton CW), więc częstotliwość wysyłamy jeszcze raz po 0,3 s.
    /// `mode` - kod jak Yaesu MD ("3" CW-U, "C" DATA-U…).
    func tune(hz: Int, mode: String?) {
        if routeToRadio(hz: hz, mode: mode) { return }
        var target = mode.flatMap(RigMode.init(rawValue:))
        if !selectedHasDataMode {                 // bez DATA: USB / LSB
            if target == .dataU { target = .usb } else if target == .dataL { target = .lsb }
        } else if target == .dataU || target == .dataL {
            dataModeRequestedAt = Date()
        }
        guard let target else {
            setFrequency(hz)
            return
        }
        // zmiana pasma: radio przy przejściu na inne pasmo często bierze tryb z pamięci pasma (np. USB zamiast
        // USB-D), więc najpierw częstotliwość, potem tryb - i tryb jeszcze raz po chwili
        let bandChange = Bands.name(for: hz) != Bands.name(for: activeFreq)
        if target == activeMode, !bandChange {
            setFrequency(hz)
            return
        }
        if isConnected, let profile = selectedProfile, !profile.covers(hz) {
            setFrequency(hz)                                       // tylko komunikat o zakresie
            return
        }
        if bandChange { setFrequency(hz) }
        setMode(target)
        if !bandChange { setFrequency(hz) }
        guard isConnected else { return }
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 350_000_000)
            guard let self else { return }
            if bandChange { self.setMode(target) }
            self.setFrequency(hz)                                  // zmiana trybu potrafi przesunąć VFO (np. CW)
        }
    }

    // MARK: Satelity (poprawka Dopplera)

    /// Przygotowanie radia (split / tryb satelitarny, tryby). `txRadio` - radio nadawcze w układzie dwóch radiostacji.
    /// IC-9700, IC-910H, IC-9100 (MAIN i SUB): half-duplex między pasmami tylko przez tryb satelitarny -
    /// dotyczy każdego sterownika (CI-V, Hamlib, rigctld / CAT2RIG).
    func satLayout(_ layout: SatLayout) -> SatLayout {
        guard layout == .split, let model = selectedProfile?.model else { return layout }
        return ["9700", "910", "9100"].contains { model.contains($0) } ? .satMode : layout
    }

    func satellitePrepare(_ requested: SatLayout, rxMode: RigMode?, txMode: RigMode?, txRadio: UUID?) {
        let layout = satLayout(requested)
        guard isConnected, let driver else { return }
        driver.satPrepare(layout, rxMode: rxMode, txMode: txMode)
        if let rxMode { rigMode = rxMode; localModeChange = Date() }
        if layout == .twoRadios, let txRadio, let tx = standby[txRadio], let txMode { tx.setMode(txMode, hz: 0) }
    }

    /// Aktualizacja częstotliwości odbioru i nadawania. Bez blokady odczytu (localFreqChange): odczyt z radia
    /// pokazuje strojenie gałką, z którego panel satelitów przesuwa częstotliwość nominalną transpondera.
    func satelliteUpdate(_ requested: SatLayout, rx requestedRX: Int?, tx requestedTX: Int?, txRadio: UUID?) {
        let layout = satLayout(requested)
        guard isConnected, let driver else { return }
        // nigdy częstotliwości spoza zakresu radia (radio KF potrafiło ustawić z nich przypadkowe pasmo)
        let rx = requestedRX.flatMap { selectedProfile?.covers($0) == false ? nil : $0 }
        let tx = requestedTX.flatMap { layout == .twoRadios || selectedProfile?.covers($0) != false ? $0 : nil }
        if rx == nil, tx == nil { return }
        if layout == .twoRadios {
            driver.satUpdate(.rxOnly, rx: rx, tx: nil)
            if let txRadio, let tx, let txDriver = standby[txRadio] {
                txDriver.setFrequency(tx)
                standbyState[txRadio]?.hz = tx
            }
        } else {
            driver.satUpdate(layout, rx: rx, tx: tx)
        }
    }

    func satelliteFinish(_ layout: SatLayout) {
        guard isConnected, let driver else { return }
        driver.satFinish(satLayout(layout))
    }

    func satelliteCTCSS(_ hz: Double?, layout: SatLayout, txRadio: UUID?) {
        if layout == .twoRadios {
            if let txRadio, let tx = standby[txRadio] { tx.setCTCSS(hz, layout: .rxOnly) }
        } else if isConnected, let driver {
            driver.setCTCSS(hz, layout: satLayout(layout))
        }
    }

    /// Ustawienie nadawania przełącza VFO w aktywnym radiu (split bez komendy VFO nadawczego, tryb satelitarny).
    func satelliteTXSwitchesVFO(_ layout: SatLayout) -> Bool {
        guard layout != .twoRadios, layout != .rxOnly, isConnected, let driver else { return false }
        return driver.satTXSwitchesVFO(satLayout(layout))
    }

    // MARK: Przemienniki

    /// Ostatnie ustawienie przemiennika było przez split (przemiennik międzypasmowy) - do wyłączenia przy końcu.
    private var repeaterUsedSplit = false

    /// Przemiennik jak w radiu: odbiór na wyjściu, **duplex** DUP− / DUP+ z przesunięciem i ton z blokadą szumów
    /// (FM-TSQ). Przemiennik międzypasmowy (przesunięcie ponad 20 MHz) - split VFO A/B.
    /// `listenOnly` - tylko odbiór na wyjściu (simpleks, bez tonu).
    func tuneRepeater(output: Int, input: Int, tone: Double?, mode: RigMode, listenOnly: Bool) {
        // kilka radiostacji: przemiennik w radiu z tym pasmem (np. 70 cm - IC-706, nie FT-710), jak przy strojeniu
        if let current = selectedProfile, !current.handles(output),
           let target = radio(for: output), target.id != current.id {
            appendLog(L("! Przemiennik {1} MHz - radio {2}", String(format: "%.4f", Double(output) / 1e6), target.name))
            select(target.id)
            if !(isConnected && selectedID == target.id) {
                pendingRepeater = (output, input, tone, mode, listenOnly)   // po połączeniu (pierwszy odczyt)
                manualFreq = output                           // zanim radio odpowie, widać wybraną częstotliwość
                manualMode = mode
                if !isConnected, !isConnecting { connect() }
                return
            }
        }
        guard isConnected, let driver else {
            appendLog(L("! Przemiennik: radio nie jest połączone"))
            return
        }
        if let profile = selectedProfile, !profile.covers(output) || (!listenOnly && !profile.covers(input)) {
            appendLog(L("! Przemiennik {1} MHz poza zakresem radia {2} ({3})", String(format: "%.4f", Double(output) / 1e6),
                        profile.name, profile.rangeLabel))
            return
        }
        if repeaterUsedSplit { driver.satFinish(.split); repeaterUsedSplit = false }
        let shift = listenOnly ? 0 : input - output
        if abs(shift) > 20_000_000 {
            driver.satPrepare(.split, rxMode: mode, txMode: mode)
            driver.satUpdate(.split, rx: output, tx: input)
            driver.setCTCSS(tone, layout: .split)
            repeaterUsedSplit = true
        } else {
            driver.satPrepare(.rxOnly, rxMode: mode, txMode: nil)
            driver.satUpdate(.rxOnly, rx: output, tx: nil)
            driver.setRepeater(shiftHz: shift, toneHz: listenOnly ? nil : tone)
        }
        rigMode = mode
        localModeChange = Date()
        rigFreq = output
        localFreqChange = Date()
        appendLog(L("! Przemiennik: odbiór {1}, nadawanie {2}{3}", String(format: "%.4f", Double(output) / 1e6),
                    String(format: "%.4f", Double(listenOnly ? output : input) / 1e6),
                    (tone.map { listenOnly ? "" : ", TSQL " + String(format: "%.1f", $0) + " Hz" } ?? "")))
    }

    /// Koniec pracy przez przemiennik: simpleks, bez tonu (i bez splitu, jeśli był użyty).
    func finishRepeater() {
        guard isConnected, let driver else { return }
        driver.setRepeater(shiftHz: 0, toneHz: nil)
        if repeaterUsedSplit { driver.satFinish(.split); repeaterUsedSplit = false }
    }

    /// Radio nadawcze dla układu dwóch radiostacji jest połączone w tle.
    func isStandbyConnected(_ id: UUID) -> Bool { standby[id] != nil }

    // MARK: Kilka radiostacji naraz

    /// Tryb kilku radiostacji: wszystkie radia połączone jednocześnie, każde na swoich pasmach (Radiostacje → Pasma).
    /// Strojenie na pasmo innego radia (przycisk pasma, spot, wpisana częstotliwość) przełącza aktywne radio -
    /// to ono ma S-metr, PTT, tryb i dźwięk. Pozostałe są odpytywane w tle co sekundę (częstotliwość i tryb).
    @Published var multiRadio = UserDefaults.standard.bool(forKey: "rig.multiRadio") {
        didSet {
            UserDefaults.standard.set(multiRadio, forKey: "rig.multiRadio")
            if multiRadio { startStandbyMaintenance() } else { for id in Array(standby.keys) { closeStandby(id) } }
        }
    }
    /// Radia połączone w tle: częstotliwość i tryb (pasek radia pokazuje je obok aktywnego).
    @Published private(set) var standbyState: [UUID: (hz: Int, mode: RigMode?)] = [:]
    private var standby: [UUID: RigDriver] = [:]
    private var standbyErrors: [UUID: String] = [:]
    /// Radio w tle, które łączy się i od razu rozłącza (np. rigctld / CAT2RIG przy wyłączonym radiu): kolejne próby
    /// coraz rzadziej (5 s … 2 min) i bez zapisywania każdej z nich w dzienniku CAT. Kasowane po pierwszym odczycie.
    private var standbyRetry: [UUID: (failures: Int, next: Date)] = [:]
    private var standbyTask: Task<Void, Never>?
    /// Radia w tle łączymy, gdy użytkownik połączył radio (Połącz / automatycznie); „Rozłącz” wyłącza to do czasu Połącz.
    private var multiActive = false
    private var pendingTune: (hz: Int, mode: String?)?
    private var pendingRepeater: (output: Int, input: Int, tone: Double?, mode: RigMode, listenOnly: Bool)?

    /// Radio dla częstotliwości: najpierw to z ręcznie wybraną listą pasm, potem dowolne z zakresem.
    func radio(for hz: Int) -> RigProfile? {
        profiles.first { $0.hasBandList && $0.handles(hz) } ?? profiles.first { !$0.hasBandList && $0.handles(hz) }
    }

    /// Strojenie na pasmo, którego aktywne radio nie obsługuje, a obsługuje inne: przełącz radio i strój je.
    /// true - przełączono (strojenie wykonane albo czeka na połączenie).
    private func routeToRadio(hz: Int, mode: String?) -> Bool {
        guard multiRadio, let current = selectedProfile, !current.handles(hz),
              let target = radio(for: hz), target.id != current.id else { return false }
        appendLog(L("! {1} - pasmo radia {2}", formatFrequency(hz), target.name))
        select(target.id)
        if isConnected, selectedID == target.id {
            tune(hz: hz, mode: mode)
        } else {
            pendingTune = (hz, mode)                          // po połączeniu (pierwszy odczyt)
            manualFreq = hz                                   // zanim radio odpowie, widać wybraną częstotliwość
            if let mode = mode.flatMap(RigMode.init(rawValue:)) { manualMode = mode }
            if !isConnected, !isConnecting { connect() }
        }
        return true
    }

    /// Aktywne radio do tła: zostaje połączone, odpytywane rzadziej.
    private func park(_ current: RigDriver, id: UUID) {
        endReleaseCheck()
        if transmitting { sendPTT(false, current) }
        txWatchdog?.cancel()
        txWatchdog = nil
        transmitting = false
        pollTask?.cancel()
        pollTask = nil
        for waiter in queryWaiters { waiter.continuation.resume(returning: nil) }
        queryWaiters.removeAll()
        standbyState[id] = (rigFreq, rigMode)
        wireStandby(current, id: id)
        standby[id] = current
        driver = nil
        isConnected = false
        powerSetting = nil
        tunerOn = nil
        meters.reset()
        if rigFreq > 0 { manualFreq = rigFreq }
        startStandbyMaintenance()
    }

    /// Radio z tła staje się aktywne - bez ponownego otwierania portu.
    private func activate(_ parked: RigDriver) {
        guard let id = selectedID else { return }
        wireActive(parked)
        driver = parked
        let state = standbyState.removeValue(forKey: id)
        rigFreq = state?.hz ?? 0
        rigMode = state?.mode
        connectedAt = Date()
        lastRX = .distantPast
        if rigFreq > 0 {
            isConnected = true
            status = L("Połączono: {1}", selectedProfile?.name ?? "")
        } else {                                              // port otwarty w tle, ale radio jeszcze nie odpowiedziało
            isConnecting = true
            status = L("Łączenie z {1}…", selectedProfile?.name ?? "")
        }
        startPolling()
    }

    private func wireStandby(_ d: RigDriver, id: UUID) {
        let name = profiles.first { $0.id == id }?.name ?? "?"
        d.onReading = { [weak self] reading in
            guard let self else { return }
            var state = self.standbyState[id] ?? (0, nil)
            if let hz = reading.freqHz, hz > 0 {
                state.hz = hz
                if self.standbyRetry[id] != nil {
                    self.standbyRetry[id] = nil                       // radio odpowiada - znów normalnie
                    self.appendLog(L("! {1} połączone w tle", name))
                }
            }
            if let mode = reading.mode { state.mode = mode }
            if self.standbyState[id]?.hz != state.hz || self.standbyState[id]?.mode != state.mode {
                self.standbyState[id] = state
            }
        }
        d.onLog = { [weak self] line in
            if line.hasPrefix("!") { self?.appendLog("[\(name)] " + line) }    // tylko komunikaty, bez ruchu CAT
        }
        d.onToken = nil
        d.onFailure = { [weak self] message in
            guard let self else { return }
            let failures = (self.standbyRetry[id]?.failures ?? 0) + 1
            let delay = Self.standbyRetryDelay(failures: failures)
            self.standbyRetry[id] = (failures, Date().addingTimeInterval(delay))
            if failures == 1 {
                self.appendLog(L("! {1} (w tle): {2}", name, message))
            } else if failures == 3 {
                self.appendLog(L("! {1} (w tle) nie odpowiada - kolejne próby coraz rzadziej (do 2 min), bez wpisów", name))
            }
            self.closeStandby(id)
        }
    }

    private func closeStandby(_ id: UUID) {
        guard let d = standby.removeValue(forKey: id) else { return }
        d.ptt(false)
        d.close()
        standbyState[id] = nil
    }

    /// Łączenie radiostacji w tle i odpytywanie ich co sekundę (gdy włączony tryb kilku radiostacji).
    private func startStandbyMaintenance() {
        guard multiRadio, standbyTask == nil else { return }
        standbyTask = Task { [weak self] in
            var tick = 0
            while !Task.isCancelled {
                guard let self, self.multiRadio else { break }
                if tick % 5 == 0, self.multiActive { self.connectMissingStandby() }
                for d in self.standby.values { d.poll(meters: false, slow: false) }
                tick += 1
                try? await Task.sleep(nanoseconds: 1_000_000_000)
            }
            self?.standbyTask = nil
        }
    }

    private func connectMissingStandby() {
        refreshPorts()
        let now = Date()
        for profile in profiles where profile.id != selectedID && standby[profile.id] == nil {
            if let retry = standbyRetry[profile.id], now < retry.next { continue }
            if profile.proto.usesSerial && (profile.port.isEmpty || !ports.contains(profile.port)) { continue }
            // ten sam port co aktywne radio (dwa profile jednego radia) - pomijamy
            if profile.proto.usesSerial, profile.port == selectedProfile?.port { continue }
            let d = Self.makeDriver(profile)
            wireStandby(d, id: profile.id)
            do {
                try d.open()
                standby[profile.id] = d
                standbyErrors[profile.id] = nil
                standbyState[profile.id] = (0, nil)
                if standbyRetry[profile.id] == nil { appendLog(L("! {1} połączone w tle", profile.name)) }
            } catch {
                let message = error.localizedDescription
                if standbyErrors[profile.id] != message {
                    standbyErrors[profile.id] = message
                    appendLog(L("! {1} (w tle): {2}", profile.name, message))
                }
            }
        }
    }

    /// Odstęp do następnej próby połączenia radia w tle po `failures` nieudanych: 5, 10, 20, 40, 80, 120 s.
    nonisolated static func standbyRetryDelay(failures: Int) -> TimeInterval {
        guard failures > 0 else { return 0 }
        return min(5 * pow(2, Double(min(failures, 10) - 1)), 120)
    }

    /// Radio bez trybu DATA wykryte w pracy: prośba o DATA-U, a radio zostało w USB - zapamiętane dla profilu.
    /// Profile, które nie przeszły w DATA (zapamiętane). Nowy klucz: stare wpisy (np. IC-7300 oznaczony błędnie
    /// przed poprawką trybu DATA) nie obowiązują.
    /// Dawniej: profile zapamiętane jako „bez DATA” po nieudanej próbie. Już nie zapamiętujemy (stare wpisy
    /// kasowane przy starcie) - zostaje tylko dla zgodności kodu.
    private var noDataLearned: Set<String> = {
        UserDefaults.standard.removeObject(forKey: "rig.noDataMode")
        UserDefaults.standard.removeObject(forKey: "rig.noDataMode2")
        return []
    }()

    /// Wybór trybu w oknie głównym: świadomy wybór DATA-U / DATA-L kasuje zapamiętane „radio bez DATA”.
    func setModeByUser(_ mode: RigMode) {
        if mode == .dataU || mode == .dataL || mode == .dataFM, let profile = selectedProfile,
           noDataLearned.contains(profile.id.uuidString) {
            noDataLearned.remove(profile.id.uuidString)
            objectWillChange.send()
            appendLog(L("{1}: tryb DATA znów włączony (wybrany ręcznie)", profile.name))
            refreshModeCode()
        }
        setMode(mode)
    }
    private var dataModeRequestedAt: Date?

    /// Aktywne radio ma tryb DATA (ustawienia profilu, znane modele bez DATA, wykrycie w pracy).
    var selectedHasDataMode: Bool {
        guard let profile = selectedProfile else { return true }
        return profile.hasDataMode && !noDataLearned.contains(profile.id.uuidString)
    }

    /// Tryb dla emisji cyfrowych: DATA-U, a w radiu bez trybu DATA - USB.
    var digitalModeCode: String { !selectedHasDataMode ? RigMode.usb.rawValue : "C" }
    var digitalModeName: String { digitalModeCode == "C" ? "DATA-U" : "USB" }
    /// Radio jest w trybie właściwym dla emisji cyfrowych (DATA-U albo USB w radiu bez DATA).
    var inDigitalMode: Bool { modeCode == digitalModeCode || modeCode == "C" }

    func appendLog(_ line: String) {
        AppLog.catLine(line)                                   // dziennik CAT także na dysku (raport dla testerów)
        logModel.lines.append(line)
        if logModel.lines.count > 200 { logModel.lines.removeFirst(logModel.lines.count - 200) }
    }
}

/// Odczyty mierników radia (S-metr przy odbiorze; moc i SWR przy nadawaniu).
@MainActor
final class RigMeters: ObservableObject {
    /// dB względem S9 (S9 = 0); nil - brak odczytu (radio rozłączone albo nie podaje S-metra).
    @Published var signalDB: Double?
    /// Szczyt S-metra (druga wskazówka) - przytrzymany wg ustawienia.
    @Published var peakDB: Double?
    @Published var watts = 0.0
    @Published var swr = 0.0
    /// ALC z ostatniego nadawania (0…1 skali miernika radia); nil - radio nie podaje ALC.
    @Published var alc: Double?
    @Published var raw = ""

    func reset() {
        signalDB = nil
        peakDB = nil
        watts = 0
        swr = 0
        alc = nil
        raw = ""
    }
}

/// Dziennik komunikacji z radiem (ostatnie 200 wpisów) - osobno, żeby wpisy nie odświeżały całego okna.
@MainActor
final class CATLogModel: ObservableObject {
    @Published var lines: [String] = []
}

/// Nazwa używana przez moduły przeniesione z FT710Control (dziennik, POTA).
typealias CATClient = RigController

private extension Array where Element == String {
    func appending(_ element: String) -> [String] { self + [element] }
}
