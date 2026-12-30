import Foundation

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
