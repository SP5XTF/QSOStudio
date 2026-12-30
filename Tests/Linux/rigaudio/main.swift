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
    for key in ["audio.perRig", "audioSettings", "audio.rxVolume", "audio.inputChannel", "txEQ.enabled", "txEQ.preset", "txEQ.gains"] { d.removeObject(forKey: key) }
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
