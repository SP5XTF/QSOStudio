import Foundation

var passed = 0, failed = 0
func check(_ ok: Bool, _ name: String) { if ok { passed += 1 } else { failed += 1; print("  BŁĄD: \(name)") } }
func equal<T: Equatable>(_ a: T, _ b: T, _ name: String) { check(a == b, "\(name): jest \(a), ma być \(b)") }

// MARK: Kalendarz - terminy opublikowane (UBA Contest Calendar, WA7BNM, SP9CXN, regulaminy organizatorów)

let stamp = DateFormatter()
stamp.locale = Locale(identifier: "en_US_POSIX")
stamp.timeZone = TimeZone(identifier: "UTC")
stamp.dateFormat = "yyyy-MM-dd HH:mm"

let published: [(String, String)] = [
    ("cq160-cw", "2026-01-23 22:00"), ("uba-ssb", "2026-01-31 13:00"), ("wpx-rtty", "2026-02-14 00:00"),
    ("pacc", "2026-02-14 12:00"), ("cq160-ssb", "2026-02-27 22:00"), ("uba-cw", "2026-02-28 13:00"),
    ("ha-dx", "2026-01-17 12:00"), ("sp-dx", "2026-04-04 15:00"), ("okom-ssb", "2026-04-11 12:00"), ("spdx-rtty", "2026-04-25 12:00"),
    ("arrl-digi", "2026-06-06 18:00"), ("aa-cw", "2026-06-20 00:00"), ("smre-ssb", "2026-06-27 12:00"),
    ("iaru", "2026-07-11 12:00"), ("iota", "2026-07-25 12:00"), ("euhfc", "2026-08-01 12:00"), ("wae-cw", "2026-08-08 00:00"),
    ("sartg", "2026-08-15 00:00"), ("yo-dx", "2026-08-22 12:00"), ("ww-digi", "2026-08-29 12:00"), ("aa-ssb", "2026-09-05 00:00"),
    ("wae-ssb", "2026-09-12 00:00"), ("sac-cw", "2026-09-19 12:00"), ("cqww-rtty", "2026-09-26 00:00"), ("yu-dx", "2026-09-26 12:00"),
    ("oc-ssb", "2026-10-03 06:00"), ("oc-cw", "2026-10-10 06:00"), ("sac-ssb", "2026-10-10 12:00"), ("wag", "2026-10-17 15:00"),
    ("cqww-ssb", "2026-10-24 00:00"), ("wae-rtty", "2026-11-14 00:00"), ("okom-cw", "2026-11-14 12:00"), ("jidx-ssb", "2026-11-14 07:00"),
    ("lz-dx", "2026-11-21 12:00"), ("cqww-cw", "2026-11-28 00:00"), ("arrl-160", "2026-12-04 22:00"), ("ft-challenge", "2026-12-05 18:00"),
    ("arrl-10", "2026-12-12 00:00"), ("okdx-rtty", "2026-12-19 00:00"), ("9a-dx", "2026-12-19 14:00"), ("darc-xmas", "2026-12-26 08:30"),
    ("rdxc", "2026-03-21 12:00"), ("cq-m", "2026-05-09 12:00"), ("raem", "2026-12-27 00:00"),
    ("rdxc", "2027-03-20 12:00"), ("cq-m", "2027-05-08 12:00"), ("raem", "2027-12-26 00:00"),
    ("arrl-rtty", "2027-01-02 18:00"), ("ha-dx", "2027-01-16 12:00"), ("cq160-cw", "2027-01-29 22:00"), ("ref-cw", "2027-01-30 06:00"),
    ("uba-ssb", "2027-01-30 13:00"), ("wpx-rtty", "2027-02-13 00:00"), ("pacc", "2027-02-13 12:00"), ("arrl-dx-cw", "2027-02-20 00:00"),
    ("cq160-ssb", "2027-02-26 22:00"), ("ref-ssb", "2027-02-27 06:00"), ("uba-cw", "2027-02-27 13:00"), ("arrl-dx-ssb", "2027-03-06 00:00"),
    ("bartg", "2027-03-20 02:00"), ("wpx-ssb", "2027-03-27 00:00"), ("sp-dx", "2027-04-03 15:00"), ("ea-rtty", "2027-04-03 12:00"),
    ("okom-ssb", "2027-04-10 12:00"), ("jidx-cw", "2027-04-10 07:00"), ("spdx-rtty", "2027-04-24 12:00"), ("helvetia", "2027-04-24 13:00"),
    ("ari", "2027-05-01 12:00"), ("volta", "2027-05-08 12:00"), ("smre-cw", "2027-05-15 12:00"), ("wpx-cw", "2027-05-29 00:00"),
    ("arrl-digi", "2027-06-05 18:00"), ("aa-cw", "2027-06-19 00:00"), ("smre-ssb", "2027-06-26 12:00"), ("iaru", "2027-07-10 12:00"),
    ("iota", "2027-07-24 12:00"), ("euhfc", "2027-08-07 12:00"), ("wae-cw", "2027-08-14 00:00"), ("sartg", "2027-08-21 00:00"),
    ("yo-dx", "2027-08-21 12:00"), ("ww-digi", "2027-08-28 12:00"), ("aa-ssb", "2027-09-04 00:00"), ("wae-ssb", "2027-09-11 00:00"),
    ("sac-cw", "2027-09-18 12:00"), ("cqww-rtty", "2027-09-25 00:00"), ("yu-dx", "2027-09-25 12:00"), ("oc-ssb", "2027-10-02 06:00"),
    ("oc-cw", "2027-10-09 06:00"), ("sac-ssb", "2027-10-09 12:00"), ("wag", "2027-10-16 15:00"), ("cqww-ssb", "2027-10-30 00:00"),
    ("wae-rtty", "2027-11-13 00:00"), ("okom-cw", "2027-11-13 12:00"), ("jidx-ssb", "2027-11-13 07:00"), ("lz-dx", "2027-11-20 12:00"),
    ("cqww-cw", "2027-11-27 00:00"), ("arrl-160", "2027-12-03 22:00"), ("ft-challenge", "2027-12-04 18:00"), ("arrl-10", "2027-12-11 00:00"),
    ("okdx-rtty", "2027-12-18 00:00"), ("9a-dx", "2027-12-18 14:00"), ("darc-xmas", "2027-12-26 08:30"),
]
let byID = Dictionary(uniqueKeysWithValues: ContestCalendar.entries.map { ($0.id, $0) })   // powtórzony id wywróci test
for (id, expected) in published {
    guard let entry = byID[id] else { check(false, "brak zawodów \(id)"); continue }
    let year = Int(expected.prefix(4))!
    let dates = ContestCalendar.starts(entry.rule, year: year).map { stamp.string(from: $0) }
    check(dates == [expected], "\(id) \(year): jest \(dates), ma być \(expected)")
}
let coveredIDs = Set(published.map(\.0))
for e in ContestCalendar.entries where e.category == .international { check(coveredIDs.contains(e.id), "\(e.id) bez sprawdzonego terminu") }
// PGA-TEST 2026 (regulamin): dni i godziny
equal(ContestCalendar.starts(byID["pga"]!.rule, year: 2026).map { stamp.string(from: $0) },
      ["2026-01-10 07:00", "2026-02-14 07:00", "2026-03-14 07:00", "2026-04-11 06:00", "2026-05-09 06:00", "2026-06-13 06:00",
       "2026-07-11 06:00", "2026-08-08 06:00", "2026-09-12 06:00", "2026-10-10 06:00", "2026-11-14 07:00", "2026-12-12 07:00"], "PGA-TEST 2026")
// 1 stycznia w sobotę (2028): ARRL RTTY Roundup dopiero tydzień później
equal(ContestCalendar.starts(byID["arrl-rtty"]!.rule, year: 2028).map { stamp.string(from: $0) }, ["2028-01-08 18:00"], "ARRL RTTY 2028")
// trwające, przełom roku, mini-zawody
let nye = stamp.date(from: "2026-12-27 17:00")!
let around = ContestCalendar.events(from: nye, to: nye.addingTimeInterval(8 * 86_400))
check(around.first?.entry.id == "hold-wlkp" && around.first!.isRunning(nye), "zawody trwające na początku listy")
check(around.contains { $0.entry.id == "arrl-rtty" }, "przełom roku")
equal(around.filter { $0.entry.kind == .ttc }.map { stamp.string(from: $0.start) }, ["2026-12-29 19:30"], "TTC co tydzień")
equal(around.filter { $0.entry.kind == .cwt }.count, 4, "CWT 4 sesje w tygodniu")
check(zip(around, around.dropFirst()).allSatisfy { $0.start <= $1.start }, "kolejność")
equal(Set(ContestCalendar.events(from: nye, to: nye.addingTimeInterval(400 * 86_400)).map(\.id)).count,
      ContestCalendar.events(from: nye, to: nye.addingTimeInterval(400 * 86_400)).count, "niepowtarzalne id")
for e in ContestCalendar.entries { if let k = e.kind { check(!e.startModes.isEmpty && e.startModes.allSatisfy(k.modes.contains), "emisje \(e.id)") } }
for k in ContestKind.allCases where k != .generic { check(ContestCalendar.entries.contains { $0.kind == k }, "\(k) w kalendarzu") }
// iCalendar
let ics = ContestCalendar.ics(around, now: nye)
check(ics.hasPrefix("BEGIN:VCALENDAR\r\n") && ics.hasSuffix("END:VCALENDAR\r\n"), "ics: ramka")
equal(ics.components(separatedBy: "BEGIN:VEVENT").count - 1, around.count, "ics: liczba wpisów")
check(ics.contains("DTSTART:20270102T180000Z\r\nDTEND:20270104T000000Z"), "ics: czas UTC")
check(ics.components(separatedBy: "\r\n").allSatisfy { $0.utf8.count <= 75 }, "ics: wiersze do 75 bajtów")

// MARK: Punktacja

func block(_ name: String, _ cq: Int, _ itu: Int, _ cont: String, _ prefix: String, _ aliases: String) -> String {
    "\(name): \(cq): \(itu): \(cont): 50.0: -20.0: -1.0: \(prefix):\n    \(aliases);\n"
}
let cty = CTYTable(text: [
    block("Poland", 15, 28, "EU", "SP", "SP,SQ,SO,SN,SR,HF,3Z"), block("Germany", 14, 28, "EU", "DL", "DL,DK"),
    block("Czech Republic", 15, 28, "EU", "OK", "OK,OL"), block("Slovak Republic", 15, 28, "EU", "OM", "OM"),
    block("Bulgaria", 20, 28, "EU", "LZ", "LZ"), block("Hungary", 15, 28, "EU", "HA", "HA,HG"),
    block("Netherlands", 14, 27, "EU", "PA", "PA,PD,PE"), block("Sweden", 14, 18, "EU", "SM", "SM,SK,7S,8S"),
    block("Denmark", 14, 18, "EU", "OZ", "OZ,5P"), block("Bear Island", 40, 18, "EU", "*JW/b", "JW/B"), block("Svalbard", 40, 18, "EU", "JW", "JW"),
    block("Sicily", 15, 28, "EU", "*IT9", "IT9"), block("Italy", 15, 28, "EU", "I", "I,IK"),
    block("United States", 5, 8, "NA", "K", "K,W,N,AA"), block("Canada", 5, 9, "NA", "VE", "VE,VA"), block("Hawaii", 31, 61, "OC", "KH6", "KH6"),
    block("Japan", 25, 45, "AS", "JA", "JA,JH"), block("Asiatic Russia", 17, 30, "AS", "UA9", "UA9,RA9,R8,UA0"), block("Kaliningrad", 15, 29, "EU", "UA2", "UA2"),
    block("Vienna Intl Ctr", 15, 28, "EU", "*4U1V", "=4U1VIC"), block("Austria", 15, 28, "EU", "OE", "OE"), block("European Russia", 16, 29, "EU", "UA", "UA,RA,R"), block("Belarus", 16, 29, "EU", "EU", "EU,EW"),
].joined())

func serial(_ k: ContestKind, _ me: CTYMatch?) -> Bool { ContestEngine.sendsSerial(kind: k, role: ContestEngine.role(kind: k, me: me)) }
func q(_ call: String, _ band: String, _ exch: String, _ mode: String = "CW") -> ContestQSOInfo {
    ContestQSOInfo(call: call, band: band, mode: mode, exchange: exch)
}
func score(_ kind: ContestKind, _ list: [ContestQSOInfo], me: String = "SP5XTF") -> ContestScore {
    ContestEngine.score(kind: kind, myCall: me, qsos: list, cty: cty)
}
func expect(_ s: ContestScore, _ points: Int, _ mults: Int, _ total: Int, _ name: String) {
    check(s.points == points && s.multipliers == mults && s.total == total,
          "\(name): \(s.points) pkt × \(s.multipliers) = \(s.total), ma być \(points) × \(mults) = \(total)")
}
// CQ WW RTTY: SP 1, DL 2, W 3; kraje 3, strefy 15+14+5, stan MA. KH6: kraj, bez stanu. 160 m poza zawodami
expect(score(.cqwwrtty, [q("SP1A", "20m", "15"), q("DL1A", "20m", "14"), q("W1AW", "20m", "05 MA")]), 6, 7, 42, "CQ WW RTTY")
expect(score(.cqwwrtty, [q("KH6A", "20m", "31 HI")]), 3, 2, 6, "CQ WW RTTY: Hawaje bez stanu")
expect(score(.cqwwrtty, [q("DL1A", "160m", "14")]), 0, 0, 0, "CQ WW RTTY: 160 m")
// WPX RTTY: 80/40 m podwójnie, prefiks raz
expect(score(.wpxrtty, [q("W1AW", "20m", "1"), q("W1AW", "40m", "2"), q("DL1A", "80m", "3"), q("SP1A", "40m", "4")]), 3 + 6 + 4 + 2, 3, 45, "CQ WPX RTTY")
// CQ 160
expect(score(.cq160, [q("SP1A", "160m", "15"), q("DL1A", "160m", "14"), q("IT9A", "160m", "15"), q("W1AW", "160m", "CT"), q("VE3A", "160m", "ON")]),
       2 + 5 + 5 + 10 + 10, 5, 160, "CQ 160")
expect(score(.cq160, [q("W1AW", "20m", "CT")]), 0, 0, 0, "CQ 160: tylko 160 m")
// ARRL RTTY: mnożniki raz w zawodach
expect(score(.arrlrtty, [q("DL1A", "20m", "001"), q("DL1A", "40m", "002"), q("W1AW", "20m", "CT"), q("KH6A", "20m", "7"), q("SP1A", "20m", "9")]), 5, 4, 20, "ARRL RTTY")
// SP DX RTTY: UA i EW 0, powiat, kontynenty
let rtty = score(.spdxrtty, [q("SP1A", "20m", "BY"), q("DL1A", "20m", "001"), q("JA1A", "20m", "002"), q("UA1A", "20m", "003"), q("EW1A", "20m", "4")])
expect(rtty, 17, 4, 17 * 4 * 2, "SP DX RTTY")
equal(rtty.factor, 2, "SP DX RTTY: kontynenty")
// OK/OM
expect(score(.okom, [q("OK1A", "20m", "BPZ"), q("OM3A", "20m", "KOS"), q("DL1A", "20m", "1"), q("SP1A", "20m", "2"), q("JA1A", "20m", "3")]),
       10 + 10 + 3 + 1 + 5, 7, 203, "OK/OM DX")
// LZ: CW i SSB osobno, mnożniki raz na pasmo
let lz = score(.lz, [q("LZ1A", "20m", "SF"), q("LZ1A", "20m", "SF", "SSB"), q("LZ1A", "20m", "SF"), q("DL1A", "20m", "28"), q("JA1A", "20m", "45")])
expect(lz, 10 + 10 + 1 + 3, 3, 72, "LZ DX")
equal(lz.dupes, 1, "LZ DX: dubel na tej samej emisji")
// SAC: tylko Skandynawia, okręgi
expect(score(.sac, [q("SM3A", "20m", "1"), q("SK3A", "20m", "2"), q("7S3B", "20m", "3"), q("SM5A", "20m", "4"), q("OZ1A", "20m", "5"), q("DL1A", "20m", "6")]),
       5, 3, 15, "SAC")
equal(["SM3ABC", "7S3A", "5P1B", "OZ/SP5XTF", "SM3ABC/7", "SM3ABC/P", "OH0X"].map(ContestEngine.callArea), ["3", "3", "1", "0", "7", "3", "0"], "SAC: okręg")
// PACC: mnożnik na pasmo i emisję
expect(score(.pacc, [q("PA1A", "20m", "NH"), q("PA1A", "20m", "NH", "SSB"), q("PD1A", "20m", "UT"), q("DL1A", "20m", "1")]), 3, 3, 9, "PACC")
// HA DX: HA nie jest mnożnikiem jako kraj
expect(score(.hadx, [q("HA1A", "20m", "BP"), q("DL1A", "20m", "1"), q("SP1A", "20m", "2"), q("JA1A", "20m", "3")]), 10 + 2 + 2 + 5, 4, 76, "HA DX")
// PGA-TEST: sama suma punktów, tylko 80 m, raz każdą emisją
expect(score(.pga, [q("SP1A", "80m", "001EL09"), q("SP1A", "80m", "002EL09", "SSB"), q("SP1A", "80m", "003EL09"), q("SP2A", "40m", "001WM01")]), 2, 0, 2, "PGA-TEST")
// RDXC: Rosja 10, obwód i kraj na paśmie; Kaliningrad osobnym krajem
expect(score(.rdxc, [q("UA1A", "20m", "SP"), q("UA9A", "20m", "CB"), q("UA2F", "20m", "KA"), q("SP1A", "20m", "1"), q("DL1A", "20m", "2"), q("JA1A", "20m", "3"),
                     q("UA1A", "20m", "SP", "SSB")]), 40 + 2 + 3 + 5, 9, 450, "RDXC")
expect(score(.rdxc, [q("UA1A", "20m", "SP"), q("UA9A", "20m", "CB"), q("DL1A", "20m", "2")], me: "RA3A"), 2 + 5 + 3, 5, 50, "RDXC: stacja rosyjska")
check(!serial(.rdxc, cty.lookup("RA3A")) && serial(.rdxc, cty.lookup("SP5XTF")), "RDXC: numer albo obwód")
// CQ-M: Europa i Azja to jeden kontynent; republiki osobno, 4U1VIC osobno od Austrii
expect(score(.cqm, [q("RA4PA", "20m", "1"), q("RA4AA", "20m", "2"), q("R8WA", "20m", "3"), q("JA1A", "20m", "4"), q("W1AW", "20m", "5"), q("SP1A", "20m", "6"),
                    q("4U1VIC", "20m", "7"), q("OE1A", "20m", "8")]), 2 * 7 + 3, 8, 136, "CQ-M")
// RAEM: 50 + różnice stopni, stacja polarna, RAEM, krótsza droga długości
func raem(_ list: [ContestQSOInfo], _ mine: String = "52N21O") -> ContestScore {
    ContestEngine.score(kind: .raem, myCall: "SP5XTF", qsos: list, cty: cty, myExchange: mine)
}
expect(raem([q("RA9A", "20m", "001 57N85O")]), 50 + 5 + 64, 0, 119, "RAEM")
expect(raem([q("UA1A", "20m", "002 69N33E")]), 50 + 17 + 12 + 100, 0, 179, "RAEM: stacja polarna")
expect(raem([q("RAEM", "20m", "003 56N38O")]), 50 + 4 + 17 + 300, 0, 371, "RAEM: stacja RAEM")
expect(raem([q("W1AW", "20m", "004 42N73W")]), 50 + 10 + 94, 0, 154, "RAEM: zachód")
expect(raem([q("UA0A", "20m", "005 52N170W")]), 50 + 169, 0, 219, "RAEM: krótszą drogą")
expect(raem([q("SP1A", "20m", "006 70N20O")], "70N20O"), 150, 0, 165, "RAEM: uczestnik polarny × 1,1")
expect(raem([q("RA9A", "20m", "001")]), 0, 0, 0, "RAEM: bez współrzędnych")
check(ContestEngine.coordinates("33S70W")! == (-33, -70) && ContestEngine.coordinates("95N20O") == nil && ContestEngine.coordinates("001 57N 85O")! == (57, 85), "RAEM: współrzędne")
equal(ContestEngine.raemCoordinates(latitude: 52.2, longitude: 21.0), "52N21O", "RAEM: moje współrzędne")
// dotychczasowe zawody bez zmian
expect(score(.cqww, [q("SP1A", "20m", "15"), q("DL1A", "20m", "14"), q("W1AW", "20m", "5")]), 4, 6, 24, "CQ WW")
expect(score(.spdx, [q("DL1A", "20m", "1"), q("JA1A", "20m", "2"), q("SP1A", "20m", "A")]), 4, 2, 8, "SP DX")

// ocena w trakcie wpisywania
let ev = ContestEngine.evaluate(kind: .pacc, myCall: "SP5XTF", call: "PA1A", band: "20m", mode: "SSB", exchange: "NH", previous: [q("PA1A", "20m", "NH")], cty: cty)
check(!ev.dupe && ev.newMultipliers.count == 1, "PACC: druga emisja to nowy mnożnik")
check(ContestEngine.evaluate(kind: .sac, myCall: "SP5XTF", call: "DL1A", band: "20m", mode: "CW", exchange: "1", previous: [], cty: cty).note != nil, "SAC: uwaga o stacji spoza Skandynawii")
// wymiana
let sp = cty.lookup("SP5XTF"), ok = cty.lookup("OK1A"), us = cty.lookup("W1AW")
equal(ContestEngine.defaultMyExchange(kind: .cqwwrtty, me: sp), "15", "moja strefa CQ")
equal(ContestEngine.defaultMyExchange(kind: .lz, me: sp), "28", "moja strefa ITU")
check(serial(.okom, sp) && !serial(.okom, ok), "OK/OM: numer albo powiat")
check(serial(.arrlrtty, sp) && !serial(.arrlrtty, us), "ARRL RTTY: numer albo stan")
check(!serial(.spdxrtty, sp) && serial(.spdxrtty, ok), "SP DX RTTY: powiat albo numer")

// MARK: Cabrillo

func cabrillo(_ kind: ContestKind, _ mode: ContestMode, _ list: [QSO], power: String = "LOW", me: String = "SP5XTF") -> [String] {
    var s = ContestSession(); s.kind = kind; s.mode = mode; s.categoryPower = power
    return Cabrillo.export(session: s, qsos: list, myCall: me, myGrid: "KO02", name: "Test", claimedScore: 1).components(separatedBy: "\r\n")
}
let ww = cabrillo(.cqwwrtty, .rtty, [QSO(call: "VA3PC", extra: ["STX_STRING": "15", "SRX_STRING": "4 ON"]), QSO(call: "DL1A", extra: ["STX_STRING": "15", "SRX_STRING": "14"])])
    .filter { $0.hasPrefix("QSO:") }.map { $0.split(separator: " ").joined(separator: " ") }
check(ww[0].hasSuffix("SP5XTF 599 15 DX VA3PC 599 04 ON"), "Cabrillo CQ WW RTTY: \(ww[0])")
check(ww[1].hasSuffix("SP5XTF 599 15 DX DL1A 599 14 DX"), "Cabrillo CQ WW RTTY: \(ww[1])")
let rl = cabrillo(.raem, .cw, [QSO(call: "UA5GGG", mode: "CW", extra: ["STX": "1", "STX_STRING": "001 57N95O", "SRX_STRING": "004 53N40O"])])
check(rl.contains { $0.hasPrefix("QSO:") && $0.split(separator: " ").joined(separator: " ").hasSuffix("SP5XTF 001 57N95O UA5GGG 004 53N40O") }, "Cabrillo RAEM bez RST")
let pga = cabrillo(.pga, .cw, [QSO(call: "SP8OOB", freqHz: 3_520_000, mode: "CW", extra: ["STX": "1", "STX_STRING": "001EL09", "SRX_STRING": "004KS01"])])
equal(pga[1], "CONTEST: PGA-TEST", "PGA: CONTEST w drugiej linii")
check(pga.contains("CATEGORY: SO-CW"), "PGA: kategoria")
check(cabrillo(.pga, .mixed, [], power: "QRP").contains("CATEGORY: SO-QRP-MIX"), "PGA: QRP")
check(cabrillo(.pga, .ssb, [], me: "DL1A").contains("CATEGORY: OPEN-SSB"), "PGA: spoza SP")
check(pga.contains { $0.split(separator: " ").joined(separator: " ").hasSuffix("SP5XTF 599 001EL09 SP8OOB 599 004KS01") }, "PGA: linia QSO")

print("  zawody i kalendarz: \(passed) OK, \(failed) błędów")
exit(failed == 0 ? 0 : 1)
