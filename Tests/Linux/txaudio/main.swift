import Foundation

var passed = 0, failed = 0
func check(_ ok: Bool, _ name: String) { if ok { passed += 1 } else { failed += 1; print("  ✗ \(name)") } }

// MARK: Logika przerw
do {
    var m = TXAudioMonitor(duration: 37, now: 100)
    check(m.check(now: 100.5, engineRunning: true, position: 10) == .ok, "start")
    check(m.check(now: 101, engineRunning: true, position: 20) == .ok, "gra")
    check(m.check(now: 102, engineRunning: true, position: 20) == .ok, "krótki postój to nie przerwa")
    check(m.check(now: 103, engineRunning: true, position: 20) == .interrupted, "odtwarzacz stoi 2 s")
    check(m.check(now: 103, engineRunning: false, position: nil) == .interrupted, "silnik stoi")
    check(m.restart(now: 104) == 4, "wznowienie według zegara")
    check(m.completed(now: 110) == .interrupted, "koniec w połowie to przerwa")
    check(m.completed(now: 137) == .finished, "koniec na końcu")
    check(m.check(now: 137, engineRunning: false, position: nil) == .finished, "silnik stanął po całości")
    check(m.restart(now: 105) != nil && m.restart(now: 106) != nil && m.restart(now: 107) == nil, "najwyżej 3 wznowienia")
    var unknown = TXAudioMonitor(duration: 37, now: 0)
    check((1...20).allSatisfy { unknown.check(now: Double($0), engineRunning: true, position: nil) == .ok }, "nieznana pozycja nie przerywa nadawania")
    var late = TXAudioMonitor(duration: 10, now: 0)
    check(late.restart(now: 9.9) == nil, "nie ma czego wznawiać")
}

// MARK: Prawdziwy TXAudioPlayer na podstawionym silniku (1000 próbek/s, wartość próbki = jej numer)
@MainActor func run(seconds: Double, _ script: (TXAudioPlayer) async -> Void) async -> (finished: Int?, lost: Bool, after: Double) {
    Fake.engines = []; Fake.deviceMissing = false
    let p = TXAudioPlayer(module: "TEST")
    var finished: Int?, lost = false, end: Double?
    let start = ProcessInfo.processInfo.systemUptime
    p.onFinished = { finished = $0; end = ProcessInfo.processInfo.systemUptime }
    p.onLost = { lost = true; end = ProcessInfo.processInfo.systemUptime }
    p.level = 0.5
    try! p.prepare(samples: (0..<Int(seconds * 1000)).map(Float.init), rate: 1000, device: 1)
    p.play()
    await script(p)
    while end == nil, ProcessInfo.processInfo.systemUptime - start < seconds + 3 {
        try? await Task.sleep(nanoseconds: 100_000_000)
        p.check()
    }
    return (finished, lost, (end ?? 1e9) - start)
}
func nap(_ s: Double) async { try? await Task.sleep(nanoseconds: UInt64(s * 1e9)) }

Task { @MainActor in
    var r = await run(seconds: 1) { p in
        check(Fake.last.player!.volume == 0.5, "poziom na starcie")
        await nap(0.2); p.level = 0.1
        check(Fake.last.player!.volume == 0.1, "suwak działa w trakcie nadawania")
    }
    check(r.finished == 0 && !r.lost && r.after >= 0.95, "całość bez przerw")

    r = await run(seconds: 2) { p in
        await nap(0.5); p.level = 0.2; Fake.last.systemStop()
        await nap(0.6)
        check(Fake.engines.count == 2 && Fake.last.isRunning, "nowy silnik po zatrzymaniu")
        check(abs(Double(Fake.last.player!.first) - 800) < 150, "dalszy ciąg od właściwego miejsca (\(Fake.last.player!.first))")
        check(Fake.last.player!.volume == 0.2, "poziom zachowany po wznowieniu")
    }
    check(r.finished == 1 && !r.lost && r.after < 2.3, "wznowione i dokończone o czasie")

    r = await run(seconds: 4) { _ in
        await nap(0.5); Fake.deviceMissing = true; Fake.last.systemStop()
    }
    check(r.lost && r.finished == nil && r.after < 3, "bez urządzenia nadawanie się kończy, a nie zostaje nośna")

    r = await run(seconds: 5) { p in
        for _ in 0..<5 { await nap(0.1); p.check() }
        Fake.last.player!.frozenAt = ProcessInfo.processInfo.systemUptime
    }
    check(r.finished == 1 && Fake.engines.count == 2, "odtwarzacz stoi, choć silnik działa - wznowienie")

    r = await run(seconds: 2) { _ in await nap(0.3); Fake.last.player!.finish() }
    check(r.finished == 1, "przedwczesne zgłoszenie końca nie udaje wysłanego obrazu")

    // raport Tomasza z 31.12: start odtwarzacza kończy się wyjątkiem, bo silnik właśnie stanął
    Fake.playRefusals = 1
    r = await run(seconds: 2) { _ in }
    check(r.finished == 1 && !r.lost && Fake.engines.count == 2, "odrzucony start odtwarzacza: wznowienie na nowym silniku")
    Fake.playRefusals = 100
    r = await run(seconds: 5) { _ in }
    check(r.lost && r.finished == nil && r.after < 3, "start odrzucany stale: nadawanie się kończy")
    Fake.playRefusals = 0

    // STOP: spóźnione zgłoszenie końca nic nie robi
    Fake.engines = []
    let p = TXAudioPlayer(module: "TEST"); var calls = 0
    p.onFinished = { _ in calls += 1 }; p.onLost = { calls += 1 }
    try! p.prepare(samples: [Float](repeating: 0, count: 1000), rate: 1000, device: 1); p.play()
    await nap(0.2); p.stop(); await nap(1.2)
    check(calls == 0, "po STOP cisza")

    // MARK: Tryby SSTV
    let d = UserDefaults.standard, plan = ModeBandPlan.sstv
    d.removeObject(forKey: ModeBandPlan.sstvVHFKey)
    check(plan.modeCode(for: 7_165_000) == "8" && plan.modeCode(for: 14_230_000) == "C" && plan.modeCode(for: 50_680_000) == "C", "KF i 6 m bez zmian")
    check(plan.modeCode(for: 144_500_000) == "A" && plan.modeCode(for: 145_800_000) == "A" && plan.modeCode(for: 432_500_000) == "A", "2 m i 70 cm: DATA-FM")
    check(plan.modeName(for: 144_500_000) == "DATA-FM", "nazwa trybu")
    check(ModeBandPlan.psk.modeCode(for: 144_138_000) == "C" && ModeBandPlan.cw.modeCode(for: 144_050_000) == "3", "inne emisje bez zmian")
    d.set("C", forKey: ModeBandPlan.sstvVHFKey)
    check(plan.modeCode(for: 144_500_000) == "C", "wybrane DATA-U")
    ModeBandMemory.remember(plan, hz: 144_174_000)
    d.set("A", forKey: ModeBandPlan.sstvVHFKey)
    check(ModeBandMemory.frequency(plan, band: "2m", fallback: 144_500_000) == 144_500_000, "FM nie bierze częstotliwości z DATA-U")
    ModeBandMemory.remember(plan, hz: 145_500_000)
    check(ModeBandMemory.frequency(plan, band: "2m", fallback: 144_500_000) == 145_500_000, "pamięć dla FM")
    d.set("C", forKey: ModeBandPlan.sstvVHFKey)
    check(ModeBandMemory.frequency(plan, band: "2m", fallback: 144_500_000) == 144_174_000, "pamięć dla DATA-U")
    ModeBandMemory.forget(plan, band: "2m"); d.set("A", forKey: ModeBandPlan.sstvVHFKey); ModeBandMemory.forget(plan, band: "2m")
    d.removeObject(forKey: ModeBandPlan.sstvVHFKey)

    print("  Dźwięk do radia: \(passed) OK, \(failed) błędów")
    exit(failed == 0 ? 0 : 1)
}
RunLoop.main.run()
