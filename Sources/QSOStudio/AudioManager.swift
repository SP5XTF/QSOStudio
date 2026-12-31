import Foundation
import AVFoundation
import AppKit
import CoreAudio
import SwiftUI
import Combine

@MainActor
final class AudioManager: ObservableObject {
    @Published private(set) var inputs: [AudioDevice] = []
    @Published private(set) var outputs: [AudioDevice] = []

    @Published var radioIn: AudioDeviceID = 0      // RX: dźwięk z radia
    @Published var speakerOut: AudioDeviceID = 0   // RX: głośniki / słuchawki Maca
    @Published var micIn: AudioDeviceID = 0 {      // TX: mikrofon Maca
        didSet {
            guard micIn != oldValue, txArmed, !keyed else { return }   // inny mikrofon - tor od nowa, nie w trakcie nadawania
            stopTXPath()
            updateTXPath(armed: txArmed)
        }
    }
    @Published var radioOut: AudioDeviceID = 0     // TX: wejście audio USB radia

    @Published var txOverUSB = false {
        didSet { if txOverUSB != oldValue, txArmed { updateTXPath(armed: txArmed) } }   // działa też przy połączonym radiu
    }
    /// Kanał dźwięku z radia. IC-9700 (i inne radia z dwoma odbiornikami) przez USB: lewy - MAIN, prawy - SUB.
    @Published var inputChannel: InputChannel = InputChannel(rawValue: UserDefaults.standard.string(forKey: "audio.inputChannel") ?? "") ?? .auto {
        didSet {
            UserDefaults.standard.set(inputChannel.rawValue, forKey: "audio.inputChannel")
            applyInputChannel()
        }
    }
    /// Śledzenie satelity w trybie satelitarnym (MAIN nadaje, SUB odbiera) - „Auto” bierze wtedy kanał SUB.
    @Published private(set) var satelliteSUB = false
    private var satelliteWatch: AnyCancellable?

    enum InputChannel: String, CaseIterable, Identifiable {
        case auto, left, right, mix
        var id: String { rawValue }
        var name: String {
            switch self {
            case .auto: return L("Auto (satelity: SUB)")
            case .left: return L("Lewy (MAIN)")
            case .right: return L("Prawy (SUB)")
            case .mix: return L("Oba (MAIN + SUB)")
            }
        }
    }

    private func applyInputChannel() {
        switch inputChannel {
        case .auto: rx.inputChannel = satelliteSUB ? 1 : 0
        case .left: rx.inputChannel = 0
        case .right: rx.inputChannel = 1
        case .mix: rx.inputChannel = -1
        }
    }
    /// Redukcja szumu w odsłuchu (DSP na Macu): poziom, filtr pasma głosu, wyrównanie głośności.
    @Published var nrLevel: AudioDenoiser.Level = .off { didSet { applyNR() } }
    @Published var nrVoiceBand = false { didSet { applyNR() } }
    @Published var nrAGC = true { didSet { applyNR() } }
    @Published var nrANF = false { didSet { applyNR() } }
    @Published var nrNB = false { didSet { applyNR() } }
    /// SNB: trzask zastępowany odtworzonym dźwiękiem (NB tylko wycisza).
    @Published var nrSNB = false { didSet { applyNR() } }
    /// Głębokość odszumiania NR4 (0…1).
    @Published var nr4Strength = 0.5 { didSet { applyNR() } }
    /// BIN: tony CW rozłożone w słuchawkach od lewej do prawej wokół tonu CW. Działa tylko w CW.
    @Published var binaural = false { didSet { applyNR(); ensureStereo() } }
    /// Blokada szumów: cisza, dopóki nikt nie mówi. Działa tylko w SSB i AM.
    @Published var squelch = false { didSet { applyNR() } }
    @Published var squelchSensitivity = 0.5 { didSet { applyNR() } }
    /// Kod trybu radia; pusty - nieznany.
    @Published private(set) var rigMode = "" { didSet { if rigMode != oldValue { applyNR() } } }
    /// Stan blokady do pokazania w oknie: true - słychać, false - wycisza, nil - nie działa.
    var squelchOpen: Bool? { listening ? rx.denoiser.squelchOpen : nil }
    /// Siła AI (RNNoise): udział wyniku sieci; reszta to oryginał - słabe stacje nie znikają.
    @Published var aiStrength = 0.7 { didSet { applyNR() } }
    /// APF (wąski filtr szczytowy CW) w odsłuchu; środek podąża za tonem dekodera CW.
    @Published var apfEnabled = false { didSet { applyNR() } }
    @Published var apfBandwidth = 100.0 { didSet { applyNR() } }
    /// Korektor (EQ) odsłuchu: gotowe ustawienie albo „Własne” po ruszeniu suwaka.
    @Published var eqEnabled = false { didSet { applyNR() } }
    /// Korektor nadawania (12 pasm): mikrofon Maca → radio.
    @Published var txEQEnabled = UserDefaults.standard.bool(forKey: "txEQ.enabled") {
        didSet { UserDefaults.standard.set(txEQEnabled, forKey: "txEQ.enabled"); applyTXEQ() }
    }
    @Published var txEQPreset: TXEQPreset = TXEQPreset(rawValue: UserDefaults.standard.string(forKey: "txEQ.preset") ?? "") ?? .flat {
        didSet {
            UserDefaults.standard.set(txEQPreset.rawValue, forKey: "txEQ.preset")
            if let gains = txEQPreset.gains, gains != txEQGains { txEQGains = gains }
        }
    }
    @Published var txEQGains: [Double] = {
        let saved = UserDefaults.standard.array(forKey: "txEQ.gains") as? [Double]
        return saved?.count == TXEqualizer.bands.count ? saved! : TXEqualizer.flat
    }() {
        didSet {
            UserDefaults.standard.set(txEQGains, forKey: "txEQ.gains")
            if txEQPreset.gains != txEQGains { txEQPreset = .custom }   // ruszony suwak - ustawienie własne
            applyTXEQ()
        }
    }

    private func applyTXEQ() {
        TXEqualizerConfig.shared.set(enabled: txEQEnabled, gains: txEQGains)
    }
    @Published var eqPreset: EQPreset = .flat {
        didSet { if let gains = eqPreset.gains, gains != eqGains { eqGains = gains } }
    }
    @Published var eqGains: [Double] = [0, 0, 0, 0, 0, 0, 0, 0] {
        didSet {
            if eqPreset.gains != eqGains { eqPreset = .custom }      // ruszony suwak - ustawienie własne
            applyNR()
        }
    }

    /// Środek APF - nie publikowany (zmienia się kilka razy na sekundę, okno nie musi się przerysowywać).
    private(set) var apfCenter = 700.0

    /// Ton z dekodera CW (albo wskazany w widmie) - APF przestraja się razem z nim.
    func setAPFCenter(_ hz: Double) {
        guard hz > 200, hz < 2000, abs(hz - apfCenter) > 1 else { return }
        apfCenter = hz
        if apfEnabled || binaural { applyNR() }
    }

    private func applyNR() {
        rx.denoiser.setConfig(AudioDenoiser.Config(level: nrLevel, voiceBand: nrVoiceBand, agc: nrAGC,
                                                   anf: nrANF, snb: nrSNB, nb: nrNB, apf: apfEnabled,
                                                   apfHz: apfCenter, apfBandwidth: apfBandwidth,
                                                   aiStrength: aiStrength, nr4Strength: nr4Strength, eq: eqEnabled, eqGains: eqGains,
                                                   band: listeningFilter.enabled, bandLow: listeningFilter.low,
                                                   bandHigh: listeningFilter.high, notches: listeningFilter.notches,
                                                   binaural: binaural && RigDSP.allowsBinaural(rigMode), binauralPitch: apfCenter,
                                                   squelch: squelch && RigDSP.allowsSquelch(rigMode),
                                                   squelchSensitivity: squelchSensitivity))
    }

    /// Radio z dźwiękiem mono: BIN potrzebuje odtwarzania stereo, więc odsłuch rusza od nowa (raz, przy włączeniu BIN).
    private func ensureStereo() {
        rx.wantsStereo = binaural
        guard rx.needsStereoRestart, listening, !rxStarting else { return }
        Task { await startRX { L("Odsłuch: {1}", $0) } }
    }

    // MARK: - Filtr odsłuchu (pasmowy FIR + wycięcia ręczne)

    /// Stan filtra w osobnym obiekcie: obserwują go tylko widmo audio i nakładka na skopie RF - przeciąganie
    /// krawędzi (dziesiątki zmian na sekundę) nie przelicza całego okna głównego.
    let listeningFilter = ListeningFilterState()

    /// Gotowe ustawienie - CW wokół tonu CW (tego samego co APF).
    func applyFilterPreset(_ preset: ListeningFilterState.Preset) {
        listeningFilter.apply(preset, pitch: apfCenter)
    }

    /// Ustawienia zapisane przyciskiem „Zapisz ustawienia” - program startuje z nimi do następnego zapisu.
    @Published private(set) var saved: AudioSettings? = AudioSettings.load()
    /// Głośność odsłuchu (zapamiętywana); wyciszenie zeruje odtwarzanie, ale pamięta ustawiony poziom.
    @Published var rxVolume: Float = UserDefaults.standard.object(forKey: "audio.rxVolume") as? Float ?? 0.8 {
        didSet {
            rx.volume = rxMuted ? 0 : rxVolume
            UserDefaults.standard.set(rxVolume, forKey: "audio.rxVolume")
        }
    }
    @Published var rxMuted = false { didSet { rx.volume = rxMuted ? 0 : rxVolume } }
    @Published var txVolume: Float = 0.7 { didSet { tx.volume = txVolume } }

    @Published private(set) var listening = false
    @Published private(set) var txReady = false
    /// Poziomy RX/TX zmieniają się kilkadziesiąt razy na sekundę - osobny obiekt, obserwowany tylko
    /// przez paski poziomu, żeby nie przerysowywać całego okna.
    let levels = AudioLevels()
    var txLevel: Float { levels.tx }
    @Published var message: String? { didSet { if let message, message != oldValue { AppLog.warn("Audio", message) } } }

    /// Widmo i waterfall liczone z dźwięku odbiornika (działa, gdy odsłuch jest włączony).
    let spectrum: SpectrumModel

    private let rx = AudioBridge(label: "qsostudio.audio.rx")
    private let analyzer = SpectrumAnalyzer(fftSize: 4096)
    /// Dodatkowy odbiorca dźwięku z radia (dekoder SSTV) - wywoływany na wątku audio.
    let sampleTap = SampleTap()
    /// Widmo audio liczone tylko wtedy, gdy jest widoczne (WIDMO AUDIO, SSTV, CW) - bez tego FFT i obraz
    /// waterfalla liczyły się przez cały czas odsłuchu.
    private let spectrumGate = SampleGate()
    private var spectrumUsers: Set<String> = []

    func setSpectrumNeeded(_ user: String, _ needed: Bool) {
        if needed { spectrumUsers.insert(user) } else { spectrumUsers.remove(user) }
        spectrumGate.set(!spectrumUsers.isEmpty)
    }
    private let tx = AudioBridge(label: "qsostudio.audio.tx")
    /// Lista urządzeń przy ponownym uruchamianiu - też poza wątkiem głównym.
    private let deviceLane = AudioLane(label: "qsostudio.audio.devices")
    private var keyed = false

    init() {
        spectrum = SpectrumModel(role: .audio)
        rx.volume = rxMuted ? 0 : rxVolume
        tx.volume = txVolume
        tx.muted = true
        tx.appliesTXEqualizer = true                       // korektor nadawania tylko w torze mikrofon → radio
        applyTXEQ()
        listeningFilter.onChange = { [weak self] in self?.applyNR() }
        applyNR()                                          // zapamiętany filtr odsłuchu i wycięcia - od startu
        // satelita w trybie satelitarnym: odbiór na SUB - w IC-9700 to prawy kanał USB (lewy - MAIN, pasmo nadawania)
        satelliteWatch = SatelliteDoppler.shared.$receivesOnSUB
            .removeDuplicates()
            .sink { [weak self] sub in
                guard let self else { return }
                self.satelliteSUB = sub
                self.applyInputChannel()
            }
        applyInputChannel()
        // Odzyskiwanie toru dźwięku: zmiana konfiguracji silnika (np. głośniki monitora znikają po jego uśpieniu),
        // wybudzenie monitora albo Maca i strażnik - odsłuch włączony, a dźwięk z radia nie płynie.
        rx.onConfigurationChange = { [weak self] in
            Task { @MainActor in self?.recoverAudio(L("zmiana urządzeń audio")) }
        }
        tx.onConfigurationChange = { [weak self] in
            Task { @MainActor in self?.recoverAudio(L("zmiana urządzeń audio")) }
        }
        let workspace = NSWorkspace.shared.notificationCenter
        workspace.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.recovery.willSleep() }
        }
        for name in [NSWorkspace.screensDidWakeNotification, NSWorkspace.didWakeNotification] {
            workspace.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in
                    self?.recovery.didWake()
                    try? await Task.sleep(nanoseconds: 2_000_000_000)      // system kończy przywracanie urządzeń
                    guard let self, self.recovery.missed || (self.listening && self.rx.secondsSinceInput > 1.5) else { return }
                    self.recoverAudio(L("wybudzenie"))
                }
            }
        }
        Task { @MainActor [weak self] in
            while true {
                try? await Task.sleep(nanoseconds: 5_000_000_000)
                guard let self else { return }
                guard self.recovery.allows(now: ProcessInfo.processInfo.systemUptime) else { continue }
                if self.recovery.missed || (self.listening && self.rx.secondsSinceInput > 5) { self.recoverAudio(L("brak dźwięku z radia")) }
            }
        }
        rx.onLevel = { [weak self, levels = self.levels] level in
            Task { @MainActor in
                levels.update(rx: level)
                self?.checkSilence(level)
            }
        }
        tx.onLevel = { [levels = self.levels] level in Task { @MainActor in levels.update(tx: level) } }
        rx.onSamples = { [analyzer = self.analyzer, tap = self.sampleTap, gate = self.spectrumGate] samples, rate in
            if gate.isOpen { analyzer.append(samples, sampleRate: rate) }   // widmo tylko, gdy ktoś je ogląda
            tap.deliver(samples, rate)                 // np. dekoder SSTV
        }
        analyzer.onSpectrum = { [weak spectrum = self.spectrum] db, rate in
            Task { @MainActor in spectrum?.ingest(db: db, sampleRate: rate) }
        }
        refreshDevices()
        if let saved {
            rxVolume = saved.rxVolume
            txVolume = saved.txVolume
            txOverUSB = saved.txOverUSB
            nrLevel = saved.nrLevel.flatMap(AudioDenoiser.Level.init(rawValue:)) ?? .off
            nrVoiceBand = saved.nrVoiceBand ?? false
            nrAGC = saved.nrAGC ?? true
            nrANF = saved.nrANF ?? false
            nrNB = saved.nrNB ?? false
            nrSNB = saved.nrSNB ?? false
            nr4Strength = saved.nr4Strength ?? 0.5
            binaural = saved.binaural ?? false
            squelch = saved.squelch ?? false
            squelchSensitivity = saved.squelchSensitivity ?? 0.5
            apfEnabled = saved.apf ?? false
            apfBandwidth = saved.apfBandwidth ?? 100
            aiStrength = saved.aiStrength ?? 0.7
            if let gains = saved.eqGains, gains.count == 8 { eqGains = gains }
            eqPreset = saved.eqPreset.flatMap(EQPreset.init(rawValue:)) ?? .flat
            if let gains = saved.eqGains, gains.count == 8, eqPreset == .custom { eqGains = gains }
            eqEnabled = saved.eq ?? false
            if saved.listening {
                Task { @MainActor [weak self] in self?.startListeningIfStopped() }
            }
        }
    }

    // MARK: - Ustawienia osobno dla każdego radia

    private var rigMemory = RigAudioMemory()
    private var activeRig: UUID?
    private var activeRigName = ""
    private var rigWatch: AnyCancellable?
    private var changeWatch: AnyCancellable?
    private var filterWatch: AnyCancellable?
    private var modeWatch: AnyCancellable?
    /// Czynny zestaw DSP radia: FM albo SSB (wszystkie pozostałe emisje). Drugi zestaw czeka w `idleDSP`.
    @Published private(set) var fmDSP = false
    private var idleDSP = RigDSP.off
    /// Czy zestawy są rozdzielone (jest radio na liście) - podpis w zakładce Audio.
    var hasRigDSP: Bool { activeRig != nil }
    private var rememberTask: Task<Void, Never>?
    private var applyingRig = false
    /// Urządzenia wskazane przez użytkownika (UID). Dobór zastępczy, gdy któregoś nie ma, nigdy ich nie zmienia -
    /// wcześniej wyłączenie radia zapisywało przy nim urządzenie zastępcze i wybór przepadał.
    private var wantedRadioIn: String?
    private var wantedRadioOut: String?
    private lazy var wantedSpeaker: String? = saved?.speakerOut
    private lazy var wantedMic: String? = saved?.micIn
    /// Wejście z pętli audio (WebSDR) zamiast radia - chwilowe, nie zapisuje się przy radiu.
    private var loopbackUID: String?

    /// Czy aktywne radio ma przypisane urządzenia (informacja w menu na pasku).
    var rigHasDevices: Bool { wantedRadioIn != nil || wantedRadioOut != nil }

    /// Połączenie z listą radiostacji (raz, przy starcie): ustawienia przełączają się razem z radiem, z każdego
    /// miejsca w programie, i zapisują się same.
    func attach(rig: RigController) {
        rigWatch = rig.$selectedID.removeDuplicates().sink { [weak self, weak rig] id in
            Task { @MainActor in
                guard let self, let rig, rig.selectedID == id else { return }
                self.rigMode = rig.modeCode
                self.switchRig(to: rig.profiles.first { $0.id == id }, fm: RigDSP.isFM(rig.modeCode))
            }
        }
        modeWatch = rig.$modeCode.removeDuplicates().sink { [weak self, weak rig] code in
            Task { @MainActor in
                // w trakcie zmiany radia tryb odczyta `switchRig`
                guard let self, let rig, rig.modeCode == code, rig.selectedID == self.activeRig else { return }
                self.rigMode = code
                if let fm = RigDSP.isFM(code) { self.switchDSP(fm: fm) }
            }
        }
        changeWatch = objectWillChange.sink { [weak self] _ in
            Task { @MainActor in self?.rememberSoon() }
        }
        filterWatch = listeningFilter.objectWillChange.sink { [weak self] _ in
            Task { @MainActor in self?.rememberSoon() }
        }
        AudioDevices.onListChange { [weak self] inputs, outputs in self?.deviceListChanged(inputs, outputs) }
    }

    private func switchRig(to profile: RigProfile?, fm: Bool?) {
        guard profile?.id != activeRig else { return }
        rememberRig()                                              // ostatnie zmiany poprzedniego radia
        let first = activeRig == nil
        activeRig = profile?.id
        activeRigName = profile?.name ?? ""
        guard let profile else { wantedRadioIn = nil; wantedRadioOut = nil; return }
        // Radio bez zapisu: urządzenia z profilu poprzedniej wersji. Pierwsze radio po aktualizacji zachowuje bieżące
        // ustawienia, a każde następne zaczyna z wyłączonym DSP - nie dziedziczy go po poprzednim radiu.
        let known = rigMemory[profile.id] != nil
        let settings = rigMemory[profile.id]
            ?? (rigMemory.all.isEmpty ? RigAudioSettings(radioIn: profile.audioInUID, radioOut: profile.audioOutUID)
                                      : .fresh(radioIn: profile.audioInUID, radioOut: profile.audioOutUID))
        applyingRig = true
        defer { applyingRig = false }
        wantedRadioIn = settings.radioIn
        wantedRadioOut = settings.radioOut
        let before = (radioIn, radioOut)
        useDevices(inputs: inputs, outputs: outputs)
        apply(settings)
        // Pierwsze radio po starcie: czego nie ma w zapisie (starsze wersje), zostaje bieżące. Zestaw FM nigdy nie
        // przejmuje ustawień SSB.
        var ssb = settings.ssb ?? currentDSP()
        if ssb.filter == nil {                                       // zapis z 1.1.0: filtr był wspólny
            let source = first ? currentDSP() : .off
            ssb.filter = source.filter; ssb.filterLow = source.filterLow; ssb.filterHigh = source.filterHigh; ssb.notches = source.notches
        }
        let fmSet = settings.fm ?? .off
        fmDSP = fm ?? settings.lastFM ?? false
        idleDSP = fmDSP ? ssb : fmSet
        apply(fmDSP ? fmSet : ssb)
        // start programu nie włącza odsłuchu, który był wyłączony
        if before != (radioIn, radioOut), !first || listening || rxStarting { restartAudioPaths() }
        AppLog.info("Audio", "radio \(profile.name) (\(known ? "zapisane ustawienia" : "bez zapisu")): z radia \(radioInName), do radia \(radioOutName), \(dspSummary)")
        reportMissingDevice()
        rememberRig()
    }

    /// Zmiana emisji na FM albo z FM (w programie lub na radiu): drugi zestaw DSP tego samego radia.
    private func switchDSP(fm: Bool) {
        guard activeRig != nil, fm != fmDSP else { return }
        let next = idleDSP
        idleDSP = currentDSP()
        applyingRig = true
        fmDSP = fm
        apply(next)
        applyingRig = false
        AppLog.info("Audio", "emisja \(fm ? "FM" : "inna niż FM"): \(dspSummary)")
        rememberRig()
    }

    private var dspSummary: String {
        "zestaw DSP \(fmDSP ? "FM" : "SSB"): redukcja szumu \(nrLevel.rawValue), korektor \(eqEnabled ? eqPreset.rawValue : "wył."), "
            + "filtr \(listeningFilter.enabled ? "wł." : "wył."), blokada szumów \(squelch ? "wł." : "wył.")"
    }

    private func currentDSP() -> RigDSP {
        RigDSP(nrLevel: nrLevel.rawValue, nrVoiceBand: nrVoiceBand, nrAGC: nrAGC, nrANF: nrANF, nrNB: nrNB, aiStrength: aiStrength,
               apf: apfEnabled, apfBandwidth: apfBandwidth, eq: eqEnabled, eqPreset: eqPreset.rawValue, eqGains: eqGains,
               filter: listeningFilter.enabled, filterLow: listeningFilter.low, filterHigh: listeningFilter.high,
               notches: listeningFilter.notches,
               nrSNB: nrSNB, nr4Strength: nr4Strength, binaural: binaural, squelch: squelch, squelchSensitivity: squelchSensitivity)
    }

    private func apply(_ s: RigAudioSettings) {
        if let v = s.inputChannel.flatMap(InputChannel.init(rawValue:)) { inputChannel = v }
        if let v = s.rxVolume { rxVolume = v }
        if let v = s.txVolume { txVolume = v }
        if let v = s.txEQPreset.flatMap(TXEQPreset.init(rawValue:)) { txEQPreset = v }
        if let v = s.txEQGains, v.count == TXEqualizer.bands.count { txEQGains = v }
        if let v = s.txEQ { txEQEnabled = v }
        if let v = s.txOverUSB { txOverUSB = v }
    }

    private func apply(_ set: RigDSP) {
        let s = set.filled
        if let v = s.nrLevel.flatMap(AudioDenoiser.Level.init(rawValue:)) { nrLevel = v }
        if let v = s.nrVoiceBand { nrVoiceBand = v }
        if let v = s.nrAGC { nrAGC = v }
        if let v = s.nrANF { nrANF = v }
        if let v = s.nrNB { nrNB = v }
        if let v = s.nrSNB { nrSNB = v }
        if let v = s.nr4Strength { nr4Strength = v }
        if let v = s.binaural { binaural = v }
        if let v = s.squelch { squelch = v }
        if let v = s.squelchSensitivity { squelchSensitivity = v }
        if let v = s.aiStrength { aiStrength = v }
        if let v = s.apf { apfEnabled = v }
        if let v = s.apfBandwidth { apfBandwidth = v }
        // suwaki po nazwie ustawienia: gotowe ustawienie nadpisuje suwaki, a „Własne” je zostawia
        if let v = s.eqPreset.flatMap(EQPreset.init(rawValue:)) { eqPreset = v }
        if let v = s.eqGains, v.count == eqGains.count { eqGains = v }
        if let v = s.eq { eqEnabled = v }
        if let on = s.filter {
            listeningFilter.restore(enabled: on, low: s.filterLow ?? 300, high: s.filterHigh ?? 2700, notches: s.notches ?? [])
        }
    }

    /// Zapis chwilę po ostatniej zmianie (suwaki zmieniają się wiele razy na sekundę).
    private func rememberSoon() {
        guard activeRig != nil, !applyingRig else { return }
        rememberTask?.cancel()
        rememberTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 500_000_000)
            guard !Task.isCancelled else { return }
            self?.rememberRig()
        }
    }

    /// Zapis ustawień aktywnego radia (także przy zamykaniu programu) i ogólnych - bez stanu odsłuchu,
    /// który zapisuje przycisk „Zapisz ustawienia”.
    func rememberRig() {
        rememberTask?.cancel()
        guard let activeRig else { return }
        rigMemory.store(RigAudioSettings(
            radioIn: wantedRadioIn, radioOut: wantedRadioOut, inputChannel: inputChannel.rawValue,
            rxVolume: rxVolume, txVolume: txVolume, txOverUSB: txOverUSB,
            txEQ: txEQEnabled, txEQPreset: txEQPreset.rawValue, txEQGains: txEQGains,
            ssb: fmDSP ? idleDSP : currentDSP(), fm: fmDSP ? currentDSP() : idleDSP, lastFM: fmDSP), for: activeRig)
        var general = currentSettings()
        general.listening = saved?.listening ?? false
        if general != saved { general.store(); saved = general }
    }

    /// Podłączono albo odłączono urządzenie audio (np. włączone radio): przypisane urządzenie wraca samo.
    private func deviceListChanged(_ newInputs: [AudioDevice], _ newOutputs: [AudioDevice]) {
        guard newInputs != inputs || newOutputs != outputs else { return }
        let before = (radioIn, radioOut, speakerOut, micIn)
        useDevices(inputs: newInputs, outputs: newOutputs)
        if before != (radioIn, radioOut, speakerOut, micIn), listening || tx.running { recoverAudio(L("zmiana urządzeń audio")) }
        reportMissingDevice()
    }

    /// Odsłuch miał grać, ale urządzenie radia jest odłączone - ruszy, gdy się pojawi.
    private var waitingForRadio = false
    private var missingDeviceMessage: String?
    /// Przypisane urządzenie jest odłączone - komunikat zamiast cichego przejścia na inne.
    private func reportMissingDevice() {
        let missing = (wantedRadioIn != nil && radioIn == 0) || (wantedRadioOut != nil && radioOut == 0)
        if missing {
            let text = L("Urządzenie audio radia {1} jest odłączone. Wróci samo po podłączeniu albo wybierz inne w zakładce AUDIO.", activeRigName)
            missingDeviceMessage = text
            message = text
        } else if let old = missingDeviceMessage {
            missingDeviceMessage = nil
            if message == old { message = nil }
        }
    }

    /// Mikrofon Maca - wspólny dla wszystkich radiostacji, zapisywany od razu.
    func selectMic(_ id: AudioDeviceID) {
        guard id == 0 || inputs.contains(where: { $0.id == id }) else { return }
        wantedMic = inputUID(id)
        micIn = id
        saveSettings()
    }

    // MARK: - Zapisane ustawienia

    /// Zapis bieżących ustawień: urządzenia (po UID), głośności, nadawanie przez USB, stan odsłuchu.
    func saveSettings() {
        let settings = currentSettings()
        settings.store()
        saved = settings
        message = nil
    }

    /// Czy bieżące ustawienia różnią się od zapisanych.
    var hasUnsavedChanges: Bool { saved != currentSettings() }

    private func currentSettings() -> AudioSettings {
        func uid(_ id: AudioDeviceID, _ list: [AudioDevice]) -> String { list.first { $0.id == id }?.uid ?? "" }
        // wskazane urządzenia, nie zastępcze (gdy wskazane jest akurat odłączone)
        func chosen(_ wanted: String?, _ current: String) -> String { (wanted ?? "").isEmpty ? current : wanted! }
        return AudioSettings(radioIn: chosen(wantedRadioIn, uid(radioIn, inputs)),
                             speakerOut: chosen(wantedSpeaker, uid(speakerOut, outputs)),
                             micIn: chosen(wantedMic, uid(micIn, inputs)),
                             radioOut: chosen(wantedRadioOut, uid(radioOut, outputs)),
                             rxVolume: rxVolume, txVolume: txVolume, txOverUSB: txOverUSB, listening: listening,
                             nrLevel: nrLevel.rawValue, nrVoiceBand: nrVoiceBand, nrAGC: nrAGC,
                             nrANF: nrANF, nrNB: nrNB, apf: apfEnabled, apfBandwidth: apfBandwidth,
                             eq: eqEnabled, eqPreset: eqPreset.rawValue, eqGains: eqGains, aiStrength: aiStrength,
                             nrSNB: nrSNB, nr4Strength: nr4Strength, binaural: binaural, squelch: squelch,
                             squelchSensitivity: squelchSensitivity)
    }

    private func startListeningIfStopped() {
        if radioIn == 0 { waitingForRadio = true }
        if !listening, !rxStarting, radioIn != 0 { startListening() }
    }

    // MARK: - Szybka zmiana radia audio (pasek narzędzi, zmiana radiostacji)

    func inputUID(_ id: AudioDeviceID) -> String { inputs.first { $0.id == id }?.uid ?? "" }
    func outputUID(_ id: AudioDeviceID) -> String { outputs.first { $0.id == id }?.uid ?? "" }
    var radioInName: String { inputs.first { $0.id == radioIn }.map { label(for: $0, in: inputs) } ?? L("— brak —") }
    /// Odsłuch (głośniki / słuchawki Maca) - 0 = domyślne wyjście systemu.
    var speakerName: String {
        outputs.first { $0.id == speakerOut }.map { label(for: $0, in: outputs) } ?? L("Domyślne wyjście systemu")
    }
    var radioOutName: String { outputs.first { $0.id == radioOut }.map { label(for: $0, in: outputs) } ?? L("— brak —") }

    /// Nazwa do list: przy dwóch urządzeniach o tej samej nazwie (dwa radia z kodekiem „USB Audio Device”)
    /// dopisujemy wyróżnik z identyfikatora - port USB (location ID), żeby dało się je odróżnić.
    func label(for device: AudioDevice, in list: [AudioDevice]) -> String {
        guard list.filter({ $0.name == device.name }).count > 1 else { return device.name }
        return device.name + " · " + Self.shortTag(device.uid)
    }

    static func shortTag(_ uid: String) -> String {
        // np. „AppleUSBAudioEngine:Burr-Brown from TI:USB Audio CODEC:14100000:2,1” → port 14100000 → „USB 141”
        let parts = uid.split(separator: ":").map(String.init)
        if let location = parts.first(where: { $0.count >= 6 && $0.allSatisfy(\.isHexDigit) }) {
            return "USB " + String(location.trimmingCharacters(in: CharacterSet(charactersIn: "0")).prefix(4))
        }
        return String(uid.suffix(6))
    }

    /// Dźwięk z innego radia: wejście RX i wyjście TX tego samego kodeka USB (to samo urządzenie, a gdy macOS
    /// rozdziela je na dwa - urządzenie o tej samej nazwie). Odsłuch i tor nadawania startują od nowa.
    func selectRadioInput(_ id: AudioDeviceID) {
        guard let device = inputs.first(where: { $0.id == id }) else { return }
        radioIn = id
        wantedRadioIn = device.uid
        loopbackUID = nil
        // to samo urządzenie (kodek USB ma wejście i wyjście), a po nazwie - tylko gdy nazwa jest jednoznaczna
        // (dwa radia z „USB Audio Device” - wcześniej brało pierwsze z nich, czyli często nie to radio)
        let sameName = outputs.filter { $0.name == device.name }
        if let output = outputs.first(where: { $0.id == id }) ?? outputs.first(where: { $0.uid == device.uid })
            ?? (sameName.count == 1 ? sameName.first : nil) {
            radioOut = output.id
            wantedRadioOut = output.uid
        }
        restartAudioPaths()
    }

    /// Wejście „Z radia” z urządzenia pętli (BlackHole) - dźwięk WebSDR do dekoderów. Wyjście do radia (TX)
    /// zostaje bez zmian (inaczej niż przy wyborze kodeka radia, który zmienia też wyjście TX).
    func useLoopbackInput(_ id: AudioDeviceID) {
        guard let device = inputs.first(where: { $0.id == id }) else { return }
        loopbackUID = device.uid
        radioIn = id
        restartAudioPaths()
        startListeningIfStopped()
    }

    /// Wejście radia z powrotem (po wyłączeniu dźwięku WebSDR).
    func restoreRadioInput(_ id: AudioDeviceID) {
        loopbackUID = nil
        if wantedRadioIn != nil {
            refreshDevices()                                       // radio mogło się w tym czasie zmienić
        } else {
            guard id != 0, inputs.contains(where: { $0.id == id }) else { return }
            radioIn = id
        }
        restartAudioPaths()
    }

    /// Wyjście odsłuchu (głośniki / słuchawki Maca) - zmiana w trakcie odsłuchu, bez jego zatrzymywania.
    func selectSpeaker(_ id: AudioDeviceID) {
        guard id == 0 || outputs.contains(where: { $0.id == id }) else { return }
        wantedSpeaker = outputUID(id)
        guard id != speakerOut else { return }
        speakerOut = id
        if listening || rxStarting {
            analyzer.reset()
            Task { await startRX { L("Odsłuch: {1}", $0) } }
        }
        saveSettings()
    }

    /// TX do radia - osobno (dwa radia: każde ma swoje wejście audio).
    func selectRadioOutput(_ id: AudioDeviceID) {
        guard let device = outputs.first(where: { $0.id == id }) else { return }
        radioOut = id
        wantedRadioOut = device.uid
        restartAudioPaths()
    }

    private func restartAudioPaths() {
        if listening {
            analyzer.reset()
            Task { await startRX { L("Odsłuch: {1}", $0) } }
        } else if radioIn != 0 {
            startListening()                                       // także zamiast trwającego uruchamiania
        }
        if tx.running, !keyed {                                    // tor nadawania - nie w trakcie nadawania
            stopTXPath()
            updateTXPath(armed: txArmed)
        }
    }

    // MARK: - Urządzenia

    func refreshDevices() {
        useDevices(inputs: AudioDevices.all(input: true), outputs: AudioDevices.all(input: false))
    }

    /// Nowa lista urządzeń: wskazane przez użytkownika (po UID), a bez wskazania - zapisane albo dobrane po nazwie.
    private func useDevices(inputs newInputs: [AudioDevice], outputs newOutputs: [AudioDevice]) {
        if inputs != newInputs { inputs = newInputs }
        if outputs != newOutputs { outputs = newOutputs }
        let loopback = loopbackUID.flatMap { uid in inputs.first { $0.uid == uid }?.id }
        let newIn = loopback ?? AudioDeviceChoice.radio(wanted: wantedRadioIn, current: radioIn, saved: saved?.radioIn,
                                                        in: inputs, looksLikeRadio: Self.looksLikeRadio)
        if radioIn != newIn { radioIn = newIn }
        let newOut = AudioDeviceChoice.radio(wanted: wantedRadioOut, current: radioOut, saved: saved?.radioOut,
                                             in: outputs, looksLikeRadio: Self.looksLikeRadio)
        if radioOut != newOut { radioOut = newOut }
        let radios = rigMemory.radioUIDs
        let newSpeaker = AudioDeviceChoice.mac(wanted: wantedSpeaker, current: speakerOut, excluding: 0, radioUIDs: radios,
                                               in: outputs, looksLikeRadio: Self.looksLikeRadio)
        if speakerOut != newSpeaker { speakerOut = newSpeaker }
        if (wantedSpeaker ?? "").isEmpty { wantedSpeaker = outputUID(newSpeaker) }     // pierwszy dobór - wraca po odłączeniu
        // Mikrofon nigdy nie jest wejściem radia.
        let newMic = AudioDeviceChoice.mac(wanted: wantedMic, current: micIn, excluding: radioIn, radioUIDs: radios,
                                           in: inputs, looksLikeRadio: Self.looksLikeRadio)
        if micIn != newMic { micIn = newMic }
        if waitingForRadio, radioIn != 0 {                         // odsłuch czekał na włączenie radia
            waitingForRadio = false
            startListeningIfStopped()
        }
    }

    private static func looksLikeRadio(_ name: String) -> Bool {
        let n = name.lowercased()
        return n.contains("usb audio") || n.contains("codec") || n.contains("ft-710") || n.contains("ft710")
    }

    // MARK: - Cisza z radia

    private var silentSince: Date?
    private var silenceWarned = false

    /// Dźwięk płynie, ale same zera (cyfrowa cisza) przez 4 s: zwykle brak zgody na mikrofon dla QSO Studio
    /// (macOS podaje wtedy ciszę zamiast błędu) albo zerowy poziom wyjścia USB w menu radia.
    private func checkSilence(_ level: Float) {
        guard listening, !keyed else { silentSince = nil; return }        // przy nadawaniu odbiór bywa wyciszony
        if level > 0.000_001 {
            silentSince = nil
            if silenceWarned { silenceWarned = false; message = nil }
            return
        }
        if silentSince == nil { silentSince = Date() }
        if !silenceWarned, let since = silentSince, Date().timeIntervalSince(since) > 4 {
            silenceWarned = true
            message = L("Z „{1}” płynie sama cisza. Sprawdź: Ustawienia systemowe → Prywatność i ochrona → Mikrofon → QSO Studio (włącz i uruchom program ponownie); w menu radia poziom wyjścia audio USB; „Kanał z radia” (Lewy / Prawy).", radioInName)
        }
    }

    // MARK: - Zgoda na mikrofon

    func ensureMicPermission() async -> Bool {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized:
            return true
        case .notDetermined:
            return await AVCaptureDevice.requestAccess(for: .audio)
        default:
            message = L("Brak zgody na mikrofon: Ustawienia systemowe → Prywatność i ochrona → Mikrofon → zaznacz QSO Studio (przy „swift run” - Terminal lub Xcode) i uruchom program ponownie")
            return false
        }
    }

    // MARK: - RX

    func toggleListening() {
        if listening {
            rx.stop()
            analyzer.reset()
            listening = false
            waitingForRadio = false
            levels.update(rx: 0)
            return
        }
        guard !rxStarting else { return }                            // jedno kliknięcie wystarczy
        startListening()
    }

    private func startListening() {
        rxStarts += 1                                                // od razu - drugie wywołanie ma to już widzieć
        Task {
            defer { rxStarts -= 1 }
            guard await ensureMicPermission() else { return }
            await startRX { L("Odsłuch: {1}", $0) }
        }
    }

    /// Trwające uruchomienia odsłuchu (nowsze zastępuje starsze, które kończy się wtedy bez komunikatu).
    private var rxStarts = 0
    private var rxStarting: Bool { rxStarts > 0 }

    /// Uruchamia odsłuch od nowa na bieżących urządzeniach. Okno działa w tym czasie normalnie.
    private func startRX(failure: (String) -> String) async {
        if radioIn == 0, wantedRadioIn != nil {                      // przypisane radio jest odłączone
            rx.stop()
            if !listening { waitingForRadio = true }                 // włączony odsłuch wznawia `recoverAudio`
            reportMissingDevice()
            return
        }
        rxStarts += 1
        defer { rxStarts -= 1 }
        rx.wantsStereo = binaural
        do {
            try await rx.start(inputID: radioIn, outputID: speakerOut)
            guard rx.running else { return }                         // zatrzymany, zanim wróciliśmy na wątek główny
            rx.muted = keyed
            listening = true
            message = nil
            if rx.needsStereoRestart {                               // BIN włączony, gdy tor mono już się uruchamiał
                try await rx.start(inputID: radioIn, outputID: speakerOut)
                rx.muted = keyed
            }
        } catch AudioError.superseded {
            return
        } catch {
            message = failure(error.localizedDescription)
        }
    }

    /// Ponowne uruchomienie torów dźwięku z odświeżoną listą urządzeń (po uśpieniu numery urządzeń mogą się zmienić).
    /// Odsłuch i wodospad FT8 (karmiony tym samym dźwiękiem) wracają same - bez ręcznego wyłączania odsłuchu.
    private var recoveringAudio = false
    private var recovery = AudioRecoveryPolicy()

    func recoverAudio(_ reason: String) {
        // co najmniej 10 s przerwy, po powolnej próbie dłużej, a przy uśpionym Macu wcale (`AudioRecoveryPolicy`)
        guard !recoveringAudio, !rxStarting else { return }
        // każda nieudana próba, z której macOS nie wrócił, zajmuje procesor do końca pracy programu
        guard rx.stuckStarts < 2, deviceLane.stuckCount < 2 else {
            let text = L("System dźwięku macOS nie odpowiada. Uruchom QSO Studio ponownie; jeśli to nie pomoże - uruchom ponownie Maca.")
            if message != text { message = text }
            return
        }
        guard recovery.allows(now: ProcessInfo.processInfo.systemUptime) else { recovery.skipped(); return }
        recoveringAudio = true
        Task { @MainActor in
            defer { recoveringAudio = false }
            try? await Task.sleep(nanoseconds: 700_000_000)
            guard !recovery.asleep else { recovery.skipped(); return }      // Mac zasnął w trakcie czekania
            let started = ProcessInfo.processInfo.systemUptime
            defer {
                let ended = ProcessInfo.processInfo.systemUptime
                recovery.attempted(started: started, ended: ended)
                if ended - started > 2 {
                    AppLog.warn("Audio", String(format: "ponowne uruchamianie dźwięku zajęło %.1f s (%@), następna próba najwcześniej za %.0f s",
                                                ended - started, reason, AudioRecoveryPolicy.pause(afterAttemptLasting: ended - started)))
                }
            }
            guard let found = try? await deviceLane.run(timeout: 10, {
                (inputs: AudioDevices.all(input: true), outputs: AudioDevices.all(input: false))
            }) else {
                message = L("Odsłuch: ponowne uruchamianie ({1}) - {2}", reason, AudioError.notResponding.localizedDescription)
                return
            }
            useDevices(inputs: found.inputs, outputs: found.outputs)
            if listening, !rxStarting {
                await startRX { L("Odsłuch: ponowne uruchamianie ({1}) - {2}", reason, $0) }
                if rx.running { AppLog.info("Audio", "odsłuch uruchomiony ponownie (\(reason))") }
            }
            if tx.running, !keyed {                            // tor mikrofonu - nie w trakcie nadawania
                stopTXPath()
                updateTXPath(armed: txArmed)
            }
        }
    }

    // MARK: - TX

    /// Mikrofon jest „na gorąco" (ale wyciszony), gdy można nadawać: przy połączonym radiu, a z zabezpieczeniem
    /// (`TXLock`) dopiero po „Odblokuj TX”. Dzięki temu start PTT nie czeka na uruchomienie silnika audio.
    func updateTXPath(armed: Bool) {
        txArmed = armed                                              // aktualny stan - sprawdzany po czekaniu na zgodę
        guard armed, txOverUSB else {
            stopTXPath()
            return
        }
        guard !tx.running, !txStarting else { return }               // jedno uruchomienie naraz
        guard micIn != radioIn else {
            message = L("Mikrofon (TX) to to samo urządzenie co „Z radia (RX)” - odbierany dźwięk trafiłby do nadajnika. Wybierz mikrofon Maca.")
            txReady = false
            return
        }
        txStarting = true
        Task {
            let again = await startTX()
            txStarting = false
            if again { updateTXPath(armed: txArmed) }                 // w trakcie zmienił się mikrofon, wyjście albo zgoda
        }
    }

    /// Zwraca true, gdy uruchamianie przerwało `stopTXPath()` - tor trzeba ustawić od nowa według bieżących warunków.
    private func startTX() async -> Bool {
        guard await ensureMicPermission() else { return false }
        // w czasie pytania o zgodę mogły się zmienić warunki (zgoda TX, opcja, inne uruchomienie)
        guard txArmed, txOverUSB, !tx.running else { return false }
        do {
            tx.muted = true
            try await tx.start(inputID: micIn, outputID: radioOut)
            guard tx.running else { return true }                    // zatrzymany, zanim wróciliśmy na wątek główny
            txReady = true
            message = nil
            return false
        } catch AudioError.superseded {
            return true
        } catch {
            txReady = false
            message = L("Audio TX: {1}", error.localizedDescription)
            return false
        }
    }

    private var txStarting = false
    private var txArmed = false

    func stopTXPath() {
        keyed = false
        tx.muted = true
        tx.stop()
        txReady = false
        levels.update(tx: 0)
        rx.muted = false
    }

    /// Zwraca false, gdy audio z Maca jest włączone, ale nie jest gotowe (wtedy nie kluczujemy radia).
    func beginTX() -> Bool {
        guard txOverUSB else { return true }
        guard txReady else {
            message = micIn == radioIn
                ? L("Nie nadaję: mikrofon (TX) to wejście z radia. Wybierz mikrofon Maca.")
                : L("Audio TX nie jest gotowe - sprawdź urządzenia i zgodę na mikrofon")
            return false
        }
        keyed = true
        rx.muted = true      // nie odtwarzaj odbioru podczas nadawania (ryzyko sprzężenia przez mikrofon)
        tx.muted = false
        return true
    }

    func endTX() {
        guard keyed || tx.muted == false else { return }
        keyed = false
        tx.muted = true
        Task {
            try? await Task.sleep(nanoseconds: 300_000_000)
            if !keyed { rx.muted = false }
        }
    }

    /// Stan nadawania radia (CAT) - odsłuch i filtry zamrożone podczas nadawania z dowolnego źródła.
    func radioTransmitting(_ on: Bool, cw: Bool) {
        rx.recoveryHold = cw ? 0.12 : 0.35
        rx.recoveryFade = cw ? 0.08 : 0.25
        if rx.radioTransmitting != on { rx.radioTransmitting = on }
    }

    func stopAll() {
        waitingForRadio = false
        txArmed = false                                              // przerwane uruchamianie mikrofonu nie ma wracać
        stopTXPath()
        rx.stop()
        analyzer.reset()
        listening = false
        levels.update(rx: 0)
    }
}

/// Poziomy audio do pasków (0…1). Publikowane najwyżej ~15 razy na sekundę i tylko przy widocznej zmianie.
@MainActor
final class AudioLevels: ObservableObject {
    @Published private(set) var rx: Float = 0
    @Published private(set) var tx: Float = 0
    private var lastRX = Date.distantPast
    private var lastTX = Date.distantPast

    func update(rx value: Float) {
        guard value == 0 ? rx != 0 : (abs(value - rx) > 0.003 && Date().timeIntervalSince(lastRX) > 0.066) else { return }
        rx = value
        lastRX = Date()
    }

    func update(tx value: Float) {
        guard value == 0 ? tx != 0 : (abs(value - tx) > 0.003 && Date().timeIntervalSince(lastTX) > 0.066) else { return }
        tx = value
        lastTX = Date()
    }
}

/// Pasek poziomu audio obserwujący tylko poziomy (nie całe AudioManager).
struct AudioLevelBar: View {
    @ObservedObject var levels: AudioLevels
    let transmit: Bool

    var body: some View {
        ProgressView(value: Double(min((transmit ? levels.tx : levels.rx) * 4, 1)))
    }
}

/// Przekazanie próbek z wątku audio do wielu odbiorców (SSTV, CW…), każdy pod własnym kluczem.
final class SampleTap: @unchecked Sendable {
    private let lock = NSLock()
    private var handlers: [String: @Sendable ([Float], Double) -> Void] = [:]

    func set(_ key: String, _ handler: (@Sendable ([Float], Double) -> Void)?) {
        lock.lock()
        handlers[key] = handler
        lock.unlock()
    }

    func deliver(_ samples: [Float], _ rate: Double) {
        lock.lock()
        let current = Array(handlers.values)
        lock.unlock()
        for handler in current { handler(samples, rate) }
    }
}

/// Zapisane ustawienia audio (urządzenia po UID - stałe między uruchomieniami).
struct AudioSettings: Codable, Equatable {
    var radioIn: String
    var speakerOut: String
    var micIn: String
    var radioOut: String
    var rxVolume: Float
    var txVolume: Float
    var txOverUSB: Bool
    var listening: Bool
    // redukcja szumu (opcjonalne - starsze zapisy ich nie mają)
    var nrLevel: Int?
    var nrVoiceBand: Bool?
    var nrAGC: Bool?
    var nrANF: Bool?
    var nrNB: Bool?
    var apf: Bool?
    var apfBandwidth: Double?
    var eq: Bool?
    var eqPreset: String?
    var eqGains: [Double]?
    var aiStrength: Double?
    var nrSNB: Bool?
    var nr4Strength: Double?
    var binaural: Bool?
    var squelch: Bool?
    var squelchSensitivity: Double?

    private static let key = "audioSettings"

    static func load() -> AudioSettings? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(AudioSettings.self, from: data)
    }

    func store() {
        if let data = try? JSONEncoder().encode(self) { UserDefaults.standard.set(data, forKey: Self.key) }
    }
}

/// Przełącznik czytany z wątku audio.
final class SampleGate: @unchecked Sendable {
    private let lock = NSLock()
    private var open = false

    var isOpen: Bool {
        lock.lock(); defer { lock.unlock() }
        return open
    }

    func set(_ value: Bool) {
        lock.lock()
        open = value
        lock.unlock()
    }
}


/// Gotowe ustawienia korektora nadawania (12 pasm: 60…3300 Hz).
enum TXEQPreset: String, CaseIterable, Identifiable {
    case flat, dx, ragchew, contest, custom
    var id: String { rawValue }

    var name: String {
        switch self {
        case .flat: return L("Płasko")
        case .dx: return L("DX - przebicie")
        case .ragchew: return L("Rozmowa - pełny głos")
        case .contest: return L("Zawody")
        case .custom: return L("Własne")
        }
    }

    /// 60, 100, 160, 250, 400, 630, 1000, 1400, 1800, 2300, 2800, 3300 Hz
    var gains: [Double]? {
        switch self {
        case .flat: return TXEqualizer.flat
        case .dx: return [-12, -10, -6, -3, -1, 0, 1, 3, 5, 6, 5, 2]
        case .ragchew: return [-4, 0, 3, 3, 1, 0, 0, 1, 2, 2, 1, 0]
        case .contest: return [-14, -12, -8, -4, -2, 0, 2, 4, 6, 7, 6, 3]
        case .custom: return nil
        }
    }
}
