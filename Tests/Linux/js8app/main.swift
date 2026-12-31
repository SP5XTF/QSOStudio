// Prawdziwe JS8Receiver i JS8Manager: dźwięk podawany w czasie rzeczywistym, cykle według zegara, wynik na liście.
import Foundation
import JS8

@MainActor func run() async -> Int32 {
    var passed = 0, failed = 0
    func check(_ ok: Bool, _ name: String) { if ok { passed += 1 } else { failed += 1; print("  ✗ \(name)") } }
    for key in UserDefaults.standard.dictionaryRepresentation().keys where key.hasPrefix("js8.") { UserDefaults.standard.removeObject(forKey: key) }

    let audio = AudioManager(), cat = CATClient(), log = LogbookStore(), ft8 = FT8Manager(), js8 = JS8Manager()
    js8.attach(audio: audio, cat: cat, logbook: log, ft8: ft8)
    check(js8.speeds == [.slow, .normal, .fast, .turbo] && !js8.inBackground, "ustawienia domyślne")
    check(audio.sampleTap.names.isEmpty, "zamknięty panel: dekoder nie dostaje dźwięku")
    js8.setPanelVisible(true); js8.setPanelVisible(true); js8.setPanelVisible(false)
    check(audio.sampleTap.names == ["js8"], "otwarty panel włącza dekoder")
    js8.enabled = false
    check(audio.sampleTap.names.isEmpty, "wyłączone dekodowanie")
    js8.enabled = true
    js8.speeds = [.ultra, .turbo]

    // strojenie
    check(js8.dialFrequency(sameBandAs: cat.activeFreq) == 14_078_000 && js8.dialFrequency(sameBandAs: 5_357_000) == nil, "częstotliwość JS8 pasma")
    check(Set(JS8Speed.dialFrequencies.compactMap(LogFrequency.band(for:))).count == JS8Speed.dialFrequencies.count, "jedna częstotliwość na pasmo")
    ft8.txEnabled = true
    js8.tune(to: 14_078_000)
    check(cat.rigFreq == 14_078_000 && cat.modes == ["C"] && cat.widened == 1 && ft8.halted == 1, "strojenie: DATA-U, filtr, koniec nadawania FT8")
    try? await Task.sleep(nanoseconds: 100_000_000)

    // „DL/SP5XTF: PJ4/K1ABC MSG HELLO WORLD” w Ultra (3 cykle po 4 s), sygnał 1,25 s za początkiem bufora
    let frames: [(String, Int32)] = [("9hOmh-KuYS3G", 1), ("J9iV2rkpm+KO", 0), ("UBXRtAS14eV+", 6)]
    let now = Date().timeIntervalSince1970
    let first = (now / 4).rounded(.up) * 4, begin = first - 0.6      // dźwięk zaczyna się w środku cyklu
    var signal = [Float](repeating: 0, count: Int((0.6 + 12.8) * 12_000))
    var seed: UInt64 = 3
    for i in signal.indices { seed = seed &* 6364136223846793005 &+ 1442695040888963407; signal[i] = (Float(seed >> 40) / 8_388_608 - 1) * 0.02 }
    for (k, f) in frames.enumerated() {
        var tones = [UInt8](repeating: 0, count: 79)
        check(js8_encode_frame(f.0, f.1, 8, &tones) != 0, "ramka \(k)")
        var phase = 0.0, n = Int((0.6 + Double(k) * 4 + 0.1) * 12_000)
        for tone in tones {
            let step = 2 * Double.pi * (1500 + Double(tone) * 31.25) / 12_000
            for _ in 0..<384 { signal[n] += 0.05 * Float(sin(phase)); phase += step; n += 1 }
        }
    }
    let wait = begin - Date().timeIntervalSince1970
    if wait > 0 { try? await Task.sleep(nanoseconds: UInt64(wait * 1e9)) }
    var position = 0, partial = false
    while position < signal.count {                          // porcje 1200 próbek (0,1 s) wtedy, gdy „przychodzą” z karty
        position += 1200
        let due = begin + Double(min(position, signal.count)) / 12_000 - Date().timeIntervalSince1970
        if due > 0 { try? await Task.sleep(nanoseconds: UInt64(due * 1e9)) }
        audio.sampleTap.feed(Array(signal[(position - 1200)..<min(position, signal.count)]))
        if js8.messages.first?.state == .receiving { partial = true }
    }
    try? await Task.sleep(nanoseconds: 700_000_000)

    check(partial, "początek wiadomości widać przed jej końcem")
    check(js8.messages.count == 1, "jedna wiadomość, jest \(js8.messages.map(\.text))")
    if let m = js8.messages.first {
        check(m.text == "DL/SP5XTF: PJ4/K1ABC MSG HELLO WORLD" && m.state == .complete && m.checksum == .ok, "treść: \(m.text)")
        check(m.speed == .ultra && abs(m.freq - 1500) < 8 && abs(m.dt) < 0.25, "prędkość, częstotliwość \(m.freq), DT \(m.dt)")
        check(m.start.timeIntervalSince1970 == first, "czas początku")
        check(js8.isToMe(m), "wiadomość do mnie")
    }
    check(js8.stations.map(\.call) == ["DL/SP5XTF"], "słyszana stacja")
    if let s = js8.stations.first { check(s.grid == "KO02" && js8.distanceText(s) == "0", "lokator ze znaku złożonego: \(s.grid)") }
    check(js8.distanceText(JS8Station(call: "DL1ABC", last: Date())).hasPrefix("~"), "bez lokatora: odległość do środka kraju")
    check(ft8.spots.first.map { $0.call == "DL/SP5XTF" && $0.mode == "JS8" && abs($0.freqHz - 14_079_500) < 8 } == true, "zgłoszenie do PSKReporter")
    js8.copyMessages()
    check(NSPasteboard.general.text.contains("Ultra") && NSPasteboard.general.text.contains("HELLO WORLD"), "kopiowanie")

    // filtr częstotliwości i zmiana pasma
    js8.selectedFreq = 900
    check(js8.shownMessages.isEmpty, "tylko wybrana częstotliwość")
    cat.rigFreq = 7_078_000
    try? await Task.sleep(nanoseconds: 100_000_000)
    check(js8.selectedFreq == nil && js8.stations.isEmpty && js8.shownMessages.count == 1, "nowe pasmo: pusta lista stacji, wiadomości zostają")
    js8.setPanelVisible(false)
    check(audio.sampleTap.names.isEmpty, "zamknięcie panelu zatrzymuje dekoder")
    js8.inBackground = true
    check(audio.sampleTap.names == ["js8"], "dekodowanie przy zamkniętym panelu")
    check(JS8Manager().speeds == [.ultra, .turbo] && JS8Manager().inBackground, "ustawienia zapamiętane")
    js8.clear()
    check(js8.messages.isEmpty, "wyczyszczenie")
    print("  JS8 w programie: \(passed) sprawdzeń, błędów: \(failed)")
    return failed == 0 ? 0 : 1
}
let code = await run()
exit(code)
