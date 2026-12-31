import Foundation
setvbuf(stdout, nil, _IONBF, 0)

// Uruchamianie dźwięku poza wątkiem głównym: silnik, który nie wraca, zatrzymanie w trakcie, kolejność uruchomień.
@MainActor var passed = 0
@MainActor var failed = 0
@MainActor func check(_ ok: Bool, _ name: String) {
    if ok { passed += 1; print("  ✓ \(name)") } else { failed += 1; print("  ✗ \(name)") }
}
func pause(_ s: Double) async { try? await Task.sleep(nanoseconds: UInt64(s * 1_000_000_000)) }
@MainActor func until(_ limit: Double = 3, _ done: () -> Bool) async -> Bool {
    let end = Date().addingTimeInterval(limit)
    while Date() < end { if done() { return true }; await pause(0.01) }
    return done()
}

/// Poziomy kanałów ostatniego bufora po podaniu dźwięku z radia.
@MainActor func heard() -> [Float] {
    Fake.captures.last!.deliver()
    let b = AVAudioPlayerNode.last!
    return (0..<Int(b.format.channelCount)).map { (b.floatChannelData![$0][63] * 100).rounded() / 100 }
}

@MainActor func tests() async {
    // AudioLane
    let lane = AudioLane(label: "test")
    let value = try? await lane.run(timeout: 1) { 7 }
    check(value == 7, "wynik zadania z kolejki")
    nonisolated(unsafe) var free = false
    nonisolated(unsafe) var ranLate = false
    async let stuckOne: Int? = try? lane.run(timeout: 0.2) { while !free { usleep(2000) }; return 1 }
    await pause(0.05)
    async let queued: Int? = try? lane.run(timeout: 0.2) { ranLate = true; return 2 }
    let results = await (stuckOne, queued)
    check(results.0 == nil && results.1 == nil && lane.stuckCount == 1, "zadanie bez końca i czekające za nim: limit czasu, jedna porzucona kolejka")
    let after = try? await lane.run(timeout: 1) { 3 }
    check(after == 3, "następne zadanie działa na nowej kolejce")
    free = true
    await pause(0.1)
    check(!ranLate, "zadanie po limicie czasu już nie rusza")

    // Odsłuch
    let m = Manager()
    m.startListeningIfStopped()
    m.startListeningIfStopped()
    check(await until { m.listening } && Fake.captures.count == 1, "odsłuch rusza raz mimo dwóch wywołań")
    Fake.captures.last!.deliver()
    check(m.rx.secondsSinceInput < 1, "próbki płyną")

    let first = Fake.captures.last!
    m.selectSpeaker(5)
    check(await until { Fake.captures.count == 2 && m.rx.running } && m.listening, "zmiana głośników: nowy tor, odsłuch dalej włączony")
    check(await until { !first.isRunning && !first.hasTap }, "stary tor zatrzymany")

    // raport z 30.12: restart odsłuchu nie wraca z systemu audio
    Fake.hangs = 1
    let begin = Date()
    m.recoverAudio("test")
    var ticks = 0
    while Date().timeIntervalSince(begin) < 1.0 { await pause(0.01); ticks += 1 }
    check(ticks > 50, "wątek główny działa w czasie zawieszonego startu (\(ticks) obiegów w 1 s)")
    check(await until { m.message?.contains("nie odpowiada") == true } && m.rx.stuckStarts == 1, "po limicie czasu komunikat")
    check(m.listening && !m.rx.running, "odsłuch czeka na następną próbę")
    m.recovery.didWake()
    m.recoverAudio("test")
    check(await until { m.rx.running } && m.message == nil, "następna próba na nowym silniku przywraca dźwięk")
    let active = Fake.captures.last!
    Fake.release = true                                      // zawieszony start jednak się kończy
    await pause(0.3)
    check(m.rx.running && active.isRunning && Fake.captures.last! !== active && !Fake.captures.last!.isRunning,
          "spóźniony start jest odrzucany i nie zastępuje działającego toru")
    Fake.release = false

    Fake.hangs = 1
    m.recovery.didWake(); m.recoverAudio("test")
    _ = await until(5) { m.rx.stuckStarts == 2 && !m.recoveringAudio }
    let count = Fake.captures.count
    m.recovery.didWake(); m.recoverAudio("test")
    await pause(1)
    check(Fake.captures.count == count && m.message?.contains("ponownie") == true, "po dwóch zawieszeniach bez dalszych prób, z prośbą o ponowne uruchomienie")
    Fake.release = true; await pause(0.1); Fake.release = false

    // zatrzymanie i zmiany w trakcie uruchamiania
    let n = Manager()
    Fake.delay = 0.2
    n.toggleListening()
    await pause(0.05)
    n.stopAll()
    await pause(0.5)
    check(!n.listening && !n.rx.running && n.message == nil, "zatrzymanie w trakcie startu: odsłuch nie wraca, bez komunikatu")
    n.radioIn = 7; n.toggleListening()
    await pause(0.05)
    n.radioIn = 8; n.restartAudioPaths()
    check(await until { n.listening && n.rx.running } && Fake.captures.last!.device == 8, "zmiana radia w trakcie startu: gra ostatnio wybrane")
    n.recoverAudio("test"); n.selectSpeaker(5)
    await pause(1.2)
    check(n.rx.running && !n.recovery.missed, "zmiana głośników w czasie ponownego uruchamiania")

    Fake.dead = [8]
    let before = Fake.captures.count
    n.restartAudioPaths()
    check(await until { n.message?.contains("nie jest gotowe") == true } && Fake.captures.count == before, "niegotowe urządzenie: komunikat, silnik nie rusza")
    Fake.dead = []

    // BIN: dwa kanały w słuchawkach
    n.restartAudioPaths(); await pause(0.05); _ = await until { n.listening && n.rx.running }
    let mono = heard()
    check(mono == [0.1] && Fake.playChannels == 1, "radio mono bez BIN: odtwarzanie jak dotąd")
    let runs = Fake.captures.count
    n.binaural = true; n.ensureStereo()
    check(await until { n.rx.running && Fake.captures.count == runs + 1 } && Fake.playChannels == 2, "włączenie BIN przy radiu mono: jeden restart, odtwarzanie stereo")
    let centre = heard()
    check(centre == [0.1, 0.1], "BIN w innej emisji niż CW: ten sam dźwięk w obu uszach")
    Fake.binaural = true
    let spread = heard()
    check(spread == [0.5, 0.25], "BIN w CW: lewy i prawy kanał osobno")
    n.binaural = false; n.ensureStereo(); n.binaural = true; n.ensureStereo(); await pause(0.1)
    check(Fake.captures.count == runs + 1, "kolejne przełączanie BIN nie przerywa odsłuchu")
    n.binaural = false; n.restartAudioPaths(); await pause(0.05)
    _ = await until { n.rx.running }
    n.binaural = true; Fake.inputChannels = 2; Fake.binaural = false
    n.restartAudioPaths(); await pause(0.05); _ = await until { n.rx.running }
    let stereo = heard()
    check(stereo == [0.1, 0.2] && !n.rx.needsStereoRestart, "radio ze stereo: BIN bez restartu, dźwięk bez zmian")
    n.rx.inputChannel = 1
    let sub = heard()
    check(sub == [0.2, 0.2], "kanał SUB w obu uszach")
    n.rx.inputChannel = 0; n.binaural = false; Fake.inputChannels = 1

    // raport Pawła SP5DNA z 31.12: macOS odrzuca odczyt dźwięku tuż po włączeniu radia
    Fake.delay = 0
    let p = Manager()
    var tries = Fake.tapAttempts
    Fake.tapRefusals = 2
    p.startListeningIfStopped()
    check(await until { p.listening && p.rx.running } && Fake.tapAttempts == tries + 3 && p.message == nil, "odrzucony odczyt: ponowne próby na nowym silniku, odsłuch rusza")
    let good = Fake.captures.last!
    good.deliver(rate: 44100)
    check(Fake.rejectedBuffers == 0, "inny format niż przy starcie: bufor nie trafia do odtwarzacza")
    await pause(0.05)
    let queued2 = AVAudioPlayerNode.last
    good.deliver(rate: 44100)
    check(Fake.rejectedBuffers == 0 && AVAudioPlayerNode.last !== queued2 && AVAudioPlayerNode.last?.format.sampleRate == 44100, "odtwarzacz podłączony w nowym formacie, dźwięk wraca")
    // zgłoszenie Toma z 31.12: AirPods (24 kHz) - silnik podaje format innego urządzenia
    for (node, engine, device, expected, name) in [
        (24000.0, 48000.0, 48000.0, 1, "AirPods jako wejście systemu, radio 48 kHz: odsłuch rusza za pierwszym razem"),
        (48000.0, 24000.0, 24000.0, 1, "AirPods wybrane w programie: odsłuch rusza za pierwszym razem"),
        (24000.0, 24000.0, 48000.0, 2, "oba formaty silnika nieaktualne: druga próba z próbkowaniem urządzenia")] {
        Fake.nodeRate = node; Fake.engineRate = engine; Fake.deviceRate = device
        tries = Fake.tapAttempts
        p.restartAudioPaths(); await pause(0.02)
        let ok = await until { p.rx.running }
        let rejected = Fake.rejectedBuffers
        if ok { Fake.captures.last!.deliver(rate: device) }
        check(ok && Fake.tapAttempts == tries + expected && Fake.rejectedBuffers == rejected
              && AVAudioPlayerNode.last?.format.sampleRate == device, name)
    }
    Fake.nodeRate = 48000; Fake.engineRate = 48000; Fake.deviceRate = 48000
    // raport Tomasza z 31.12: głośniki monitora zniknęły w trakcie ponownego uruchamiania odsłuchu
    Fake.playRefusals = 1
    p.recovery.didWake(); p.recoverAudio("test")
    check(await until { Fake.playRefusals == 0 && !p.recoveringAudio && p.rx.running } && p.listening && p.message == nil, "odtwarzacz odrzucony przy wznawianiu: druga próba, odsłuch wraca")
    Fake.playRefusals = 100
    p.recovery.didWake(); p.recoverAudio("test")
    check(await until { p.message?.contains("nie jest gotowe") == true } && p.listening && !p.rx.running, "odtwarzacz odrzucany stale: komunikat, odsłuch czeka na następną próbę")
    Fake.playRefusals = 0
    _ = await until { !p.recoveringAudio }
    p.recovery.didWake(); p.recoverAudio("test")
    check(await until { p.rx.running } && p.message == nil, "głośniki wróciły: następna próba przywraca odsłuch")
    let q = Manager()
    tries = Fake.tapAttempts
    Fake.tapRefusals = 100
    q.startListeningIfStopped()
    check(await until { q.message?.contains("nie jest gotowe") == true } && !q.listening && Fake.tapAttempts == tries + 4, "odczyt odrzucany stale: cztery próby i komunikat")
    Fake.tapRefusals = 0
    q.toggleListening()
    check(await until { q.listening && q.rx.running }, "po komunikacie odsłuch można włączyć ręcznie")
    p.stopAll(); q.stopAll()
    Fake.delay = 0.2

    // mikrofon do radia
    n.updateTXPath(armed: true)
    await pause(0.05)
    n.micIn = 9; n.stopTXPath(); n.updateTXPath(armed: true)
    check(await until { n.txReady } && Fake.captures.last!.device == 9, "zmiana mikrofonu w trakcie startu: gotowy nowy")
    check(n.beginTX() && !n.tx.muted, "PTT otwiera mikrofon")
    n.stopTXPath()
    check(!n.txReady && n.tx.muted && !n.tx.running, "zatrzymanie mikrofonu od razu")
    n.updateTXPath(armed: true)
    await pause(0.05)
    n.updateTXPath(armed: false)
    await pause(0.6)
    check(!n.txReady && !n.tx.running, "cofnięta zgoda w trakcie startu: mikrofon nie rusza")
    n.updateTXPath(armed: true)
    await pause(0.05)
    n.stopAll()
    await pause(0.6)
    check(!n.txReady && !n.tx.running, "zamknięcie okna w trakcie startu: mikrofon nie wraca")
    check(Fake.mainThreadCalls == 0, "żadnych wywołań silnika na wątku głównym (\(Fake.mainThreadCalls))")
}

Task { @MainActor in
    await tests()
    print("Testy uruchamiania dźwięku: \(passed) OK, \(failed) błędów")
    exit(failed == 0 ? 0 : 1)
}
dispatchMain()
