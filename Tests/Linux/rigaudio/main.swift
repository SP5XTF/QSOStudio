import Foundation

// Ustawienia audio osobno dla każdego radia: przełączanie, wyłączone radio, ponowne podłączenie, restart programu.
setvbuf(stdout, nil, _IONBF, 0)
@MainActor var passed = 0
@MainActor var failed = 0
@MainActor func check(_ ok: Bool, _ name: String) {
    if ok { passed += 1; print("  ✓ \(name)") } else { failed += 1; print("  ✗ \(name)") }
}
func pause(_ s: Double) async { try? await Task.sleep(nanoseconds: UInt64(s * 1_000_000_000)) }

// urządzenia jak w raporcie z 30.12: dwa kodeki o tej samej nazwie, interfejs drugiego radia i monitor
func dev(_ id: UInt32, _ name: String, _ uid: String) -> AudioDevice { AudioDevice(id: id, name: name, uid: uid) }
@MainActor func plug(_ ins: [AudioDevice], _ outs: [AudioDevice]) async {
    AudioDevices.ins = ins; AudioDevices.outs = outs
    AudioDevices.handler?(ins, outs)
    await pause(0.05)
}
let other = dev(10, "USB Audio Device", "usb:11"), yaesu = dev(11, "USB Audio Device", "usb:12")
let icomIn = dev(12, "Input", "dongle:in"), icomOut = dev(13, "Speaker", "dongle:out")
let mic = dev(14, "Mikrofon", "mic"), dax = dev(15, "AetherSDR DAX 1", "dax"), loop = dev(16, "BlackHole 2ch", "bh")
let monitor = dev(20, "LM34-E330CA", "monitor"), mac = dev(21, "Głośniki (Mac mini)", "mac")
let allIn = [icomIn, other, yaesu, dax, mic, loop], allOut = [monitor, icomOut, other, yaesu, mac]
func without(_ list: [AudioDevice], _ uids: String...) -> [AudioDevice] { list.filter { !uids.contains($0.uid) } }

@MainActor func tests() async {
    let d = UserDefaults.standard
    for key in ["audio.perRig", "audioSettings", "audio.rxVolume", "audio.inputChannel", "txEQ.enabled", "txEQ.preset", "txEQ.gains", "audio.filter.enabled", "audio.filter.low", "audio.filter.high", "audio.filter.notches"] { d.removeObject(forKey: key) }
    AudioDevices.ins = allIn; AudioDevices.outs = allOut
    let ft = RigProfile(name: "FT-710", audioInUID: "usb:12", audioOutUID: "usb:12"), ic = RigProfile(name: "IC-706")
    let rig = RigController(); rig.profiles = [ft, ic]; rig.selectedID = ft.id
    func start() async -> AudioManager { let a = AudioManager(); a.attach(rig: rig); await pause(0.05); return a }
    func select(_ p: RigProfile) async { rig.selectedID = p.id; await pause(0.05) }

    var a = await start()
    check(a.radioIn == 11 && a.radioOut == 11, "urządzenia z profilu poprzedniej wersji przechodzą do nowego zapisu")
    check(!a.listening, "start programu nie włącza odsłuchu, który był wyłączony")
    a.selectSpeaker(20); a.selectMic(14)
    a.toggleListening(); await pause(0.05)
    a.rxVolume = 0.3; a.txVolume = 0.5; a.nrLevel = .strong; a.inputChannel = .left; a.eqGains = [1, 2, 3, 4, 5, 6, 7, 8]; a.eqEnabled = true
    a.txEQPreset = .dx
    await select(ic)
    a.selectRadioInput(12); a.selectRadioOutput(13)
    a.rxVolume = 0.9; a.txVolume = 0.2; a.nrLevel = .off; a.inputChannel = .mix; a.eqPreset = .warm; a.txOverUSB = true; a.txEQPreset = .flat
    await select(ft)
    check(a.radioIn == 11 && a.radioOut == 11 && AudioBridge.last["qsostudio.audio.rx"]! == (11, 20), "powrót do FT-710: jego urządzenia, odsłuch gra z niego")
    check(a.rxVolume == 0.3 && a.txVolume == 0.5 && a.nrLevel == .strong && a.inputChannel == .left && !a.txOverUSB, "powrót do FT-710: głośności, redukcja szumu, kanał, audio z Maca")
    check(a.eqPreset == .custom && a.eqGains == [1, 2, 3, 4, 5, 6, 7, 8] && a.eqEnabled && a.txEQPreset == .dx, "powrót do FT-710: korektory")
    await select(ic)
    check(a.radioIn == 12 && a.radioOut == 13 && a.rxVolume == 0.9 && a.txVolume == 0.2 && a.nrLevel == .off && a.inputChannel == .mix
          && a.eqPreset == .warm && a.txOverUSB && a.txEQPreset == .flat, "IC-706: jego ustawienia")
    check(a.speakerOut == 20 && a.micIn == 14, "głośniki i mikrofon wspólne")

    // wyłączenie radia nie zmienia zapisu (przyczyna zgłoszenia)
    await plug(without(allIn, "dongle:in"), without(allOut, "dongle:out"))
    check(a.radioIn == 0 && a.radioOut == 0, "wyłączone radio: bez urządzenia, a nie urządzenie drugiego radia")
    check(a.message?.contains("IC-706") == true, "komunikat, którego radia urządzenia brakuje")
    await pause(0.7)
    let stored = RigAudioMemory()[ic.id]
    check(stored?.radioIn == "dongle:in" && stored?.radioOut == "dongle:out", "zapis przy radiu bez zmian")
    await plug([dev(30, "Input", "dongle:in")] + without(allIn, "dongle:in"), [dev(31, "Speaker", "dongle:out")] + without(allOut, "dongle:out"))
    check(a.radioIn == 30 && a.radioOut == 31, "po włączeniu radia te same urządzenia, choć mają nowe numery")
    check(a.message == nil || a.message?.contains("odłączone") == false, "komunikat znika")
    AudioDevices.ins = allIn; AudioDevices.outs = allOut
    await plug(allIn, allOut)

    // przełączenie na wyłączone radio i jego włączenie
    await plug(without(allIn, "usb:12"), without(allOut, "usb:12"))
    await select(ft)
    check(a.radioIn == 0 && a.radioOut == 0, "drugi kodek o tej samej nazwie nie udaje FT-710")
    await pause(0.7)
    await plug(allIn, allOut)
    check(a.radioIn == 11 && a.radioOut == 11 && RigAudioMemory()[ft.id]?.radioIn == "usb:12", "FT-710 włączone później: wraca samo")

    // numer urządzenia przejęty przez inne
    await plug([dev(11, "USB Audio Device", "usb:11"), dev(10, "USB Audio Device", "usb:12")], [monitor, dev(11, "USB Audio Device", "usb:11"), dev(10, "USB Audio Device", "usb:12")])
    check(a.radioIn == 10 && a.radioOut == 10, "numery zamienione miejscami: decyduje identyfikator")
    await plug(allIn, allOut)

    // monitor po uśpieniu
    await plug(allIn, without(allOut, "monitor"))
    check(a.speakerOut == 21, "monitor znika: głośniki Maca, nie wyjście do drugiego radia")
    await plug(allIn, allOut)
    check(a.speakerOut == 20, "monitor wraca: odsłuch znów na nim")

    // WebSDR
    a.useLoopbackInput(16); await pause(0.05)
    a.refreshDevices(); await pause(0.7)
    check(a.radioIn == 16 && RigAudioMemory()[ft.id]?.radioIn == "usb:12", "WebSDR: wejście z pętli, zapis radia bez zmian")
    a.restoreRadioInput(11); await pause(0.05)
    check(a.radioIn == 11, "koniec WebSDR: wejście radia")

    // ponowne uruchomienie programu
    a.saveSettings(); a.rxVolume = 0.33; a.rememberRig()
    let was = a.listening
    a.stopAll()
    AudioDevices.ins = without(allIn, "usb:12"); AudioDevices.outs = without(allOut, "usb:12")
    a = await start()
    check(was && a.radioIn == 0 && !a.listening && a.rxVolume == 0.33, "restart przy wyłączonym radiu: głośność jest, urządzenia brak")
    await plug(allIn, allOut)
    check(a.radioIn == 11 && a.listening, "włączenie radia: urządzenie wraca i rusza odsłuch włączony przed zamknięciem")
    await select(ic)
    check(a.radioIn == 12 && a.radioOut == 13 && a.rxVolume == 0.9, "po restarcie drugie radio też ma swoje ustawienia")
    check(!a.hasUnsavedChanges, "bez napisu „Zmiany niezapisane” po samym przełączeniu radia")

    // FT-710 na 80 m LSB z poziomem „Głos DX”, korektorem i filtrem, potem IC-706 w FM (zgłoszenie z 31.12)
    await select(ft)
    a.nrLevel = .dx; a.nrVoiceBand = true; a.nrANF = true; a.eqPreset = .dxVoice; a.eqEnabled = true; a.apfEnabled = true
    a.listeningFilter.apply(.ssbNarrow, pitch: 700); a.listeningFilter.toggleNotch(at: 1000, tolerance: 10)
    let vhf = RigProfile(name: "Radio FM"); rig.profiles.append(vhf)
    await select(vhf)
    check(a.nrLevel == .off && !a.nrVoiceBand && !a.nrANF && !a.eqEnabled && a.eqPreset == .flat && a.eqGains.allSatisfy { $0 == 0 } && !a.apfEnabled,
          "radio bez zapisu: DSP wyłączony, nic nie zostaje po FT-710")
    check(!a.listeningFilter.enabled && a.listeningFilter.notches.isEmpty && a.listeningFilter.low == 300, "radio bez zapisu: filtr odsłuchu wyłączony")
    check(a.denoiserConfig.map { $0.level == .off && !$0.eq && !$0.band && $0.notches.isEmpty } == true, "tor dźwięku dostał te ustawienia")
    a.nrNB = true; a.listeningFilter.set(low: 200, high: 3000); await pause(0.7)
    check(RigAudioMemory()[vhf.id]?.ssb?.filterHigh == 3000, "zmiana filtra zapisuje się sama, także wyłączonego")
    await select(ft)
    check(a.nrLevel == .dx && a.nrVoiceBand && a.nrANF && !a.nrNB && a.eqPreset == .dxVoice && a.eqEnabled && a.apfEnabled, "powrót do FT-710: cały DSP")
    check(a.listeningFilter.enabled && a.listeningFilter.low == 400 && a.listeningFilter.high == 2400 && a.listeningFilter.notches == [1000]
          && a.denoiserConfig.map { $0.level == .dx && $0.eq && $0.band && $0.bandLow == 400 && $0.notches == [1000] } == true, "powrót do FT-710: filtr i wycięcia, też w torze dźwięku")
    await select(vhf)
    check(a.nrLevel == .off && a.nrNB && !a.eqEnabled && !a.listeningFilter.enabled && a.listeningFilter.high == 3000, "drugie radio: jego DSP i filtr")

    // zapis drugiego radia z wersji 1.1.0 (bez filtra)
    let old = RigProfile(name: "Zapis 1.1.0"); rig.profiles.append(old)
    let flat = #"{"\#(old.id)":{"nrLevel":2,"eq":true,"eqPreset":"warm","rxVolume":0.6},"\#(ft.id)":{"nrLevel":6,"filter":true,"filterLow":400,"filterHigh":2400,"notches":[1000]}}"#
    d.set(flat.data(using: .utf8), forKey: "audio.perRig")
    a.stopAll(); rig.selectedID = ft.id
    a = await start()
    await select(old)
    check(a.nrLevel == .medium && !a.listeningFilter.enabled && a.listeningFilter.notches.isEmpty, "zapis z 1.1.0: jego DSP, bez filtra po FT-710")
    check(a.eqEnabled && a.eqPreset == .warm && a.rxVolume == 0.6, "zapis z 1.1.0: korektor i głośność")
    await select(ft)
    check(a.nrLevel == .dx && a.listeningFilter.enabled && a.listeningFilter.low == 400, "zapis z 1.1.1: DSP i filtr stają się zestawem SSB")

    // SSB i FM na jednym radiu
    func mode(_ code: String) async { rig.modeCode = code; await pause(0.05) }
    a.eqPreset = .dxVoice; a.eqEnabled = true
    await mode("4")
    check(a.fmDSP && a.nrLevel == .off && !a.eqEnabled && a.eqPreset == .flat && !a.listeningFilter.enabled && a.listeningFilter.notches.isEmpty, "LSB → FM: zestaw FM czysty, bez „Głosu DX” i korektora")
    check(a.denoiserConfig.map { $0.level == .off && !$0.eq && !$0.band } == true, "LSB → FM: też w torze dźwięku")
    a.nrLevel = .light; a.nrNB = true; a.rxVolume = 0.55
    await mode("B"); await mode("A")
    check(a.fmDSP && a.nrLevel == .light, "FM-N i DATA-FM: ten sam zestaw FM")
    await mode("")
    check(a.fmDSP && a.nrLevel == .light, "tryb jeszcze nieznany: bez zmiany zestawu")
    await mode("2")
    check(!a.fmDSP && a.nrLevel == .dx && !a.nrNB && a.eqEnabled && a.eqPreset == .dxVoice && a.listeningFilter.enabled && a.listeningFilter.notches == [1000], "FM → USB: DSP zestawu SSB")
    check(a.rxVolume == 0.55, "głośność wspólna dla emisji")
    for code in ["3", "5", "8", "C"] { await mode(code) }
    check(!a.fmDSP && a.nrLevel == .dx, "CW, AM i DATA: zestaw SSB")

    // dwa radia, każde w innej emisji; tryb nowego radia przychodzi po przełączeniu
    await select(vhf)
    a.nrLevel = .medium; await mode("4"); a.nrLevel = .strong
    await select(ft); await mode("1")
    check(a.nrLevel == .dx, "FT-710 w LSB po radiu w FM: zestaw SSB FT-710")
    await mode("4")
    check(a.nrLevel == .light && a.nrNB, "FT-710 w FM: jego zestaw FM")
    await select(vhf)
    check(a.fmDSP && a.nrLevel == .strong, "drugie radio w FM: jego zestaw FM")
    await mode("1")
    check(a.nrLevel == .medium, "drugie radio w SSB: jego zestaw SSB")
    await mode("4"); await pause(0.7)
    a.stopAll(); rig.modeCode = ""
    a = await start()
    check(a.fmDSP && a.nrLevel == .strong, "restart programu, tryb jeszcze nieznany: ostatni zestaw")
    await mode("1")
    check(a.nrLevel == .medium, "restart programu: zestaw SSB też zapisany")
    await select(ic); await select(ft)

    // SNB, NR4, BIN i blokada szumów: osobno dla radia i emisji
    await mode("2")
    a.nrSNB = true; a.nr4Strength = 0.8; a.squelch = true; a.squelchSensitivity = 0.7; a.binaural = true
    if !a.listening { a.toggleListening() }
    await pause(0.05)
    check(a.denoiserConfig.map { $0.snb && $0.nr4Strength == 0.8 && $0.squelch && $0.squelchSensitivity == 0.7 && !$0.binaural } == true, "USB: SNB, NR4 i blokada szumów w torze, BIN czeka na CW")
    await mode("3"); a.setAPFCenter(620)
    check(a.denoiserConfig.map { $0.binaural && $0.binauralPitch == 620 && !$0.squelch && $0.snb } == true, "CW: BIN wokół tonu CW, blokada szumów nie tnie telegrafii")
    await mode("C")
    check(a.denoiserConfig.map { !$0.binaural && !$0.squelch && $0.snb } == true, "DATA: bez BIN i blokady szumów")
    await mode("4")
    check(!a.nrSNB && !a.squelch && !a.binaural && a.nr4Strength == 0.5, "FM: zestaw FM bez nowych filtrów")
    await mode("5")
    check(a.nrSNB && a.squelch && a.binaural && a.squelchSensitivity == 0.7 && a.denoiserConfig?.squelch == true, "AM: zestaw SSB z blokadą szumów")
    await select(ic)
    check(!a.nrSNB && !a.squelch && !a.binaural, "drugie radio: nowe filtry wyłączone")
    await pause(0.7)
    let starts = AudioBridge.starts
    a.squelch = true; a.nrSNB = true; await pause(0.05)
    check(AudioBridge.starts == starts, "SNB i blokada szumów nie przerywają odsłuchu")
    a.squelch = false; a.nrSNB = false
    await select(ft); await pause(0.7); a.stopAll()
    a = await start()
    check(a.nrSNB && a.squelch && a.binaural && a.nr4Strength == 0.8, "restart programu: nowe filtry zapisane")
    a.nrSNB = false; a.squelch = false; a.binaural = false

    // pierwsze uruchomienie po starej wersji przy radiu w FM
    a.nrLevel = .maximum; a.saveSettings(); a.stopAll()
    d.removeObject(forKey: "audio.perRig"); rig.modeCode = "4"
    a = await start()
    check(a.nrLevel == .off, "aktualizacja przy radiu w FM: zestaw FM czysty")
    await mode("1")
    check(a.nrLevel == .maximum, "aktualizacja przy radiu w FM: dotychczasowy DSP w zestawie SSB")

    // nowe radio bez wyboru
    let new = RigProfile(name: "FTX-1"); rig.profiles.append(new)
    await select(new); await pause(0.7)
    check(RigAudioMemory()[new.id]?.radioIn == nil && !a.rigHasDevices, "nowe radio: nic nie jest zapisywane jako wybór, dopóki go nie ma")
    for key in ["audio.perRig", "audioSettings"] { d.removeObject(forKey: key) }
}
Task { @MainActor in
    await tests()
    print("  Ustawienia audio radia: \(passed) OK, \(failed) błędów")
    exit(failed == 0 ? 0 : 1)
}
dispatchMain()
