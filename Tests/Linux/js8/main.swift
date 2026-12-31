// JS8: dekoder C przez ten sam kod Swift co w aplikacji, składanie wiadomości i lista stacji.
// Wzorce (messages.tsv, frames.tsv) powstały w oryginalnym koderze JS8Call (commit a7ff1be, GPL-3.0).
import Foundation
import JS8

var passed = 0, failed = 0
func check(_ ok: Bool, _ name: String) {
    if ok { passed += 1 } else { failed += 1; print("  ✗ \(name)") }
}
let dir = CommandLine.arguments[1]
func lines(_ file: String) -> [[String]] {
    try! String(contentsOfFile: dir + "/" + file, encoding: .utf8).split(separator: "\n")
        .map { $0.components(separatedBy: "\t") }
}
let t0 = Date(timeIntervalSince1970: 1_798_675_200)          // pełna minuta - początek cyklu każdej prędkości

func unpacked(_ code: String, _ flags: Int32, _ speed: JS8Speed, cycle: Int, freq: Double = 1500, snr: Int = -10) -> JS8Frame {
    var m = js8_message_t()
    check(js8_unpack(code, flags, &m) != 0, "rozpakowanie \(code)")
    var f = JS8Decoder.frame(m, speed: speed, slot: t0.addingTimeInterval(Double(cycle) * speed.period))
    f.freq = freq; f.snr = snr
    return f
}
func frames(_ row: [String]) -> (speed: JS8Speed, list: [(String, Int32)]) {
    (JS8Speed(rawValue: Int32(row[0])!)!, row[1].split(separator: " ").map {
        let p = $0.split(separator: ","); return (String(p[0]), Int32(p[1])!) })
}

// 1. Prędkości zgodne z modułem C
for s in JS8Speed.allCases {
    check(Double(js8_period(s.rawValue)) == s.period, "cykl \(s.name)")
    check(abs(8 * 12000 / Double(js8_symbol_samples(s.rawValue)) - s.bandwidth) < 0.5, "szerokość \(s.name)")
}

// 2. Ramki → tony: takie same jak w JS8Call
for row in lines("frames.tsv") {
    var tones = [UInt8](repeating: 0, count: 79)
    let ok = js8_encode_frame(row[1], Int32(row[2])!, Int32(row[0])!, &tones)
    check(ok != 0 && tones.map { String($0) }.joined() == row[3], "tony \(row[1])")
    var m = js8_message_t()
    _ = js8_unpack(row[1], Int32(row[2])!, &m)
    let f = JS8Decoder.frame(m, speed: .normal, slot: t0)
    check(f.text.trimmingCharacters(in: .whitespaces) == row[4], "treść \(row[1]): „\(f.text)” zamiast „\(row[4])”")
}

// 3. Składanie wiadomości: tekst jak wpisany w JS8Call
let messages = lines("messages.tsv")
for row in messages {
    let (speed, list) = frames(row)
    var a = JS8Assembler(), last: JS8Message?, ids = Set<UUID>()
    for (i, f) in list.enumerated() {
        for m in a.add(unpacked(f.0, f.1, speed, cycle: i, freq: 1500 + Double(i))) { last = m; ids.insert(m.id) }
    }
    check(last?.text == row[2], "wiadomość „\(row[2])”, jest „\(last?.text ?? "-")”")
    check(last?.state == .complete && last?.hasGaps == false && ids.count == 1, "stan „\(row[2])”")
    let sum = [" MSG ", " MSG TO:", " QUERY CALL ", " CMD ", "> "].contains { row[2].contains($0) }
    check(last?.checksum == (sum ? .ok : JS8Message.Checksum.none), "suma kontrolna „\(row[2])”: \(String(describing: last?.checksum))")
}

// 4. Pola wiadomości
func assemble(_ index: Int, skip: Int? = nil) -> (JS8Message?, JS8Assembler) {
    let (speed, list) = frames(messages[index])
    var a = JS8Assembler(), last: JS8Message?
    for (i, f) in list.enumerated() where i != skip { last = a.add(unpacked(f.0, f.1, speed, cycle: i)).last }
    return (last, a)
}
func index(_ text: String) -> Int { messages.firstIndex { $0[2] == text }! }
let snr = assemble(index("DL/SP5XTF: KN4CRD SNR -07")).0
check(snr?.from == "DL/SP5XTF" && snr?.to == "KN4CRD" && snr?.command == "SNR" && snr?.report == -7, "raport: nadawca, adresat, wartość")
let relay = assemble(index("DL/SP5XTF: PJ4/K1ABC MSG HELLO WORLD")).0
check(relay?.from == "DL/SP5XTF" && relay?.to == "PJ4/K1ABC" && relay?.command == "MSG", "dwa znaki złożone")
let cq = assemble(index("SP5XTF: @ALLCALL CQ CQ CQ KO02")).0
check(cq?.isCQ == true && cq?.grid == "KO02" && cq?.isHeartbeat == false, "CQ z lokatorem")
check(assemble(index("DL/SP5XTF: @HB HEARTBEAT KO02")).0?.isHeartbeat == true, "heartbeat")
check(assemble(index("SP5DNA: HELLO WORLD THIS IS A TEST")).0?.from == "SP5DNA", "nadawca z początku zwykłego tekstu")
check(assemble(index("SP5XTF: @APRSIS GRID KO02AA")).0?.grid == "KO02AA", "lokator z polecenia GRID")

// 5. Zgubione ramki
let long = index("SP5XTF: KN4CRD MSG HELLO TO ALL MY FRIENDS IN POLAND AND BEYOND")
let middle = assemble(long, skip: 1).0
check(middle?.hasGaps == true && middle?.text.contains("…") == true && middle?.from == "SP5XTF" && middle?.checksum == JS8Message.Checksum.none, "brak środka")
let noStart = assemble(long, skip: 0).0
check(noStart?.hasGaps == true && noStart?.text.hasPrefix("…") == true && noStart?.from == "", "brak początku")
var (noEnd, open) = assemble(long, skip: 3)
check(noEnd?.state == .receiving, "bez końca: wiadomość czeka")
check(open.closeStale(now: t0.addingTimeInterval(60)).isEmpty, "czekanie nie za krótkie")
let stale = open.closeStale(now: t0.addingTimeInterval(120))
check(stale.count == 1 && stale[0].state == .broken && stale[0].id == noEnd?.id, "porzucona wiadomość jest zamykana")

// 6. Kilka stacji naraz, przemieszane ramki, ta sama prędkość i różne częstotliwości; sąsiad na innej prędkości
var many = JS8Assembler(), texts: [UUID: JS8Message] = [:]
let normal = messages.enumerated().filter { $0.element[0] == "0" }.map(\.offset)
for cycle in 0..<12 {
    for (k, idx) in normal.enumerated().reversed() {
        let list = frames(messages[idx]).list
        if cycle < list.count {
            for m in many.add(unpacked(list[cycle].0, list[cycle].1, .normal, cycle: cycle, freq: 500 + Double(k) * 60)) { texts[m.id] = m }
        }
    }
}
check(Set(texts.values.map(\.text)) == Set(normal.map { messages[$0][2] }) && texts.count == normal.count, "\(normal.count) stacji naraz")
var two = JS8Assembler()
let first = frames(messages[long]).list[0], second = frames(messages[long]).list[1]
_ = two.add(unpacked(first.0, first.1, .normal, cycle: 0))
let other = two.add(unpacked(second.0, second.1, .fast, cycle: 1)).last
check(other?.hasGaps == true, "inna prędkość na tej samej częstotliwości to inna stacja")
check(two.add(unpacked(first.0, first.1, .normal, cycle: 0, freq: 1503)).isEmpty, "drugi dekod tego samego sygnału pominięty")
let restart = two.add(unpacked(first.0, first.1, .normal, cycle: 2))
check(restart.count == 2 && restart[0].state == .broken && restart[1].state == .receiving, "nowa wiadomość zamyka poprzednią")
check(two.closeAll().count == 2 && two.closeAll().isEmpty, "zmiana częstotliwości radia zamyka wszystko")

// 7. Przekłamana suma kontrolna, znaki spoza alfabetu
var bad = JS8Assembler(), badResult: JS8Message?
for (i, f) in frames(messages[long]).list.enumerated() {
    var frame = unpacked(f.0, f.1, .normal, cycle: i)
    if i == 1 { frame.text = "HELLA TO ALL MY " }
    badResult = bad.add(frame).last
}
check(badResult?.checksum == .bad, "błędna suma kontrolna")
check(JS8Assembler.checksum16("HELLO WORLD") == "5GA", "CRC-16 jak w JS8Call")
for (raw, want) in [("A\\U0142B", "AłB"), ("U+0141ODZ", "ŁODZ"), ("\\UD83D\\UDE00", "😀"), ("5+5 U+ZZZZ \\U12", "5+5 U+ZZZZ \\U12"), ("U+0007", "U+0007"), ("", "")] {
    check(JS8Assembler.unescape(raw) == want, "znaki: \(raw)")
}

// 8. Słyszane stacje
var heard = JS8Heard()
for m in [snr, cq, relay].compactMap({ $0 }) { heard.add(m) }
check(heard.stations.count == 2 && heard.stations["SP5XTF"]?.grid == "KO02", "lista stacji")
if var weak = cq { weak.from = "XX9XX"; weak.lowQuality = true; heard.add(weak) }
if var text = cq { text.from = "HELLO"; heard.add(text) }
check(heard.stations.count == 2, "niepewne dekody i napisy bez cyfry nie są stacjami")

// 9. Cały tor: nagranie z pasma (JS8Call, tests/) i synteza z szumem → ten sam kod co w aplikacji
func wav(_ file: String) -> [Float] {
    guard let d = FileManager.default.contents(atPath: dir + "/" + file), d.count > 44 else { return [] }
    return stride(from: 44, to: d.count - 1, by: 2).map { Float(Int16(bitPattern: UInt16(d[$0]) | UInt16(d[$0 + 1]) << 8)) / 32768 }
}
let air = JS8Decoder.decode(wav("onair.wav"), speed: .normal, slot: t0)
let expected = Set(lines("onair.tsv").map { $0[0] })
check(!expected.isEmpty && Set(air.map { $0.text.trimmingCharacters(in: .whitespaces) }) == expected, "nagranie z pasma: \(air.map(\.text))")

var seed: UInt64 = 7
func gauss() -> Float {
    func u() -> Double { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return Double(seed >> 11) / 9007199254740992 }
    return Float(sqrt(-2 * log(max(u(), 1e-12))) * cos(2 * Double.pi * u()))
}
for row in messages.prefix(10) where row[2].hasPrefix("SP5XTF") {
    let (speed, list) = frames(row)
    let nsps = Int(js8_symbol_samples(speed.rawValue)), count = Int(speed.period * 12000)
    // SNR w 2500 Hz: szybkie prędkości potrzebują silniejszego sygnału
    let db = [JS8Speed.slow: -20.0, .normal: -17, .fast: -14, .turbo: -11, .ultra: -6][speed]!
    let amp = Float(sqrt(2 * 2500.0 / 6000 * pow(10, db / 10))) * 0.05
    var a = JS8Assembler(), last: JS8Message?, snrs: [Int] = []
    for (i, f) in list.enumerated() {
        var tones = [UInt8](repeating: 0, count: 79)
        _ = js8_encode_frame(f.0, f.1, speed.rawValue, &tones)
        var x = (0..<count).map { _ in gauss() * 0.05 }
        var phase = 0.0, n = Int((Double(js8_start_delay(speed.rawValue)) + 0.15) * 12000)
        for tone in tones {
            let step = 2 * Double.pi * (1234 + Double(tone) * 12000 / Double(nsps)) / 12000
            for _ in 0..<nsps where n < count { x[n] += amp * Float(sin(phase)); phase += step; n += 1 }
        }
        for d in JS8Decoder.decode(x, speed: speed, slot: t0.addingTimeInterval(Double(i) * speed.period)) {
            snrs.append(d.snr); last = a.add(d).last
        }
    }
    check(last?.text == row[2] && last?.state == .complete && last?.checksum == .ok, "\(speed.name) w szumie: „\(last?.text ?? "-")”")
    check(!snrs.isEmpty && snrs.allSatisfy { abs(Double($0) - db) <= 2 }, "\(speed.name): SNR \(snrs) zamiast \(db)")
}
print("  JS8: \(passed) sprawdzeń, błędów: \(failed)")
exit(failed == 0 ? 0 : 1)
