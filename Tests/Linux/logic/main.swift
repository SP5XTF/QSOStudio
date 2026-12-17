import Foundation

var passed = 0, failed = 0
func check(_ cond: Bool, _ name: String, _ detail: @autoclosure () -> String = "") {
    if cond { passed += 1 } else { failed += 1; print("✗ \(name) \(detail())") }
}
func json(_ s: String) -> [String: Any] { try! JSONSerialization.jsonObject(with: s.data(using: .utf8)!) as! [String: Any] }

// MARK: SOTA
do {
    let real = json(#"{"id":123456,"timeStamp":"2026-12-17T10:23:45.123","activatorCallsign":"sp9abc/p","associationCode":"SP","summitCode":"BZ-001","summitDetails":"Tarnica, 1346m, 8 points","frequency":"14.062","mode":"cw","comments":"CQ SOTA","callsign":"SP5XTF"}"#)
    let s = POTASpot(sota: real)!
    check(s.source == .sota, "SOTA: źródło")
    check(s.activator == "SP9ABC/P", "SOTA: znak wielkimi", s.activator)
    check(s.reference == "SP/BZ-001", "SOTA: numer z asocjacją", s.reference)
    check(abs(s.frequencyKHz - 14062) < 0.01, "SOTA: kHz", "\(s.frequencyKHz)")
    check(s.mode == "CW", "SOTA: emisja")
    check(s.parkName == "Tarnica", "SOTA: nazwa szczytu", s.parkName)
    check(s.location == "1346m, 8 points", "SOTA: opis", s.location)
    check(s.spotter == "SP5XTF", "SOTA: zgłaszający")
    check(s.id == "SOTA|SP9ABC/P|SP/BZ-001", "SOTA: id", s.id)
    var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!
    check(c.component(.hour, from: s.spotTime) == 10 && c.component(.minute, from: s.spotTime) == 23, "SOTA: czas z ułamkiem sekund")
    check(POTAManager.program(of: s) == "SP", "SOTA: program = asocjacja")
    // numer już z asocjacją (jak w mockach klienta), częstotliwość z przecinkiem i dopiskiem
    let mock = json(#"{"id":1,"timeStamp":"2026-03-04T18:30:00","activatorCallsign":"KI7MT","associationCode":"W7I","summitCode":"W7I/SI-001","summitDetails":"Borah Peak","frequency":"7,032 cw","mode":"CW","comments":"","callsign":"X"}"#)
    let m = POTASpot(sota: mock)!
    check(m.reference == "W7I/SI-001", "SOTA: bez podwójnej asocjacji", m.reference)
    check(abs(m.frequencyKHz - 7032) < 0.01, "SOTA: „7,032 cw”", "\(m.frequencyKHz)")
    check(m.location == "W7I", "SOTA: opis bez przecinka → asocjacja", m.location)
    check(POTASpot(sota: json(#"{"activatorCallsign":"","frequency":"14.062"}"#)) == nil, "SOTA: brak znaku → nil")
    check(POTASpot(sota: json(#"{"activatorCallsign":"SP1A","frequency":"QRT"}"#)) == nil, "SOTA: zła częstotliwość → nil")
    check(POTASpot(sota: json(#"{"activatorCallsign":"SP1A","summitCode":"BZ-001","associationCode":"SP","frequency":14.285}"#))?.frequencyKHz == 14285,
          "SOTA: częstotliwość jako liczba")
}

// MARK: WWFF
do {
    let w = json(#"{"id":99,"activator":"sp5xtf/p","spotter":"DL1ABC","frequency_khz":7144.5,"mode":"SSB","remarks":"tnx","reference":"spff-0123","reference_name":"Kampinoski PN","latitude":52.3,"longitude":20.5,"spot_time":1797500000}"#)
    let s = POTASpot(wwff: w)!
    check(s.source == .wwff, "WWFF: źródło")
    check(s.reference == "SPFF-0123", "WWFF: numer", s.reference)
    check(s.frequencyKHz == 7144.5, "WWFF: kHz")
    check(s.grid == "KO02ih" || s.grid.hasPrefix("KO02"), "WWFF: lokator z położenia", s.grid)
    check(s.spotTime == Date(timeIntervalSince1970: 1797500000), "WWFF: czas epoki")
    check(s.parkName == "Kampinoski PN" && s.comments == "tnx", "WWFF: nazwa i uwagi")
    check(POTAManager.program(of: s) == "SPFF", "WWFF: program", POTAManager.program(of: s))
    let noPos = POTASpot(wwff: json(#"{"activator":"G0ABC","frequency_khz":"14244","reference":"GFF-0001","latitude":0,"longitude":0,"spot_time":"1797500000"}"#))!
    check(noPos.grid == "", "WWFF: 0,0 → brak lokatora")
    check(noPos.frequencyKHz == 14244, "WWFF: kHz jako tekst")
    check(noPos.spotTime == Date(timeIntervalSince1970: 1797500000), "WWFF: czas jako tekst")
}

// MARK: Numery z dziennika
do {
    var q = QSO(); q.extra = ["SIG": "POTA", "SIG_INFO": "US-0001@US-ME, US-0002"]
    check(POTAManager.parkRefs(of: q) == ["US-0001", "US-0002"], "Refs: POTA z SIG_INFO", "\(POTAManager.parkRefs(of: q))")
    q.extra = ["SOTA_REF": "sp/bz-001", "SIG": "WWFF", "SIG_INFO": "spff-0001"]
    check(POTAManager.parkRefs(of: q) == ["SP/BZ-001", "SPFF-0001"], "Refs: SOTA + WWFF z SIG", "\(POTAManager.parkRefs(of: q))")
    q.extra = ["POTA_REF": "SP-0001", "WWFF_REF": "SPFF-0002"]
    check(POTAManager.parkRefs(of: q) == ["SP-0001", "SPFF-0002"], "Refs: POTA_REF + WWFF_REF", "\(POTAManager.parkRefs(of: q))")
}

// MARK: QO-100 spoty
do {
    check(QO100Station.downlink(for: DXSpot(frequencyHz: 10_489_750_000, comment: "")) == 10_489_750_000, "QO: downlink")
    check(QO100Station.downlink(for: DXSpot(frequencyHz: 2_400_250_000, comment: "")) == 10_489_750_000, "QO: uplink → downlink")
    check(QO100Station.downlink(for: DXSpot(frequencyHz: 739_750_000, comment: "QO-100 ssb")) == 10_489_750_000, "QO: za LNB z komentarzem")
    check(QO100Station.downlink(for: DXSpot(frequencyHz: 739_750_000, comment: "")) == nil, "QO: 739 MHz bez komentarza → nil")
    check(QO100Station.downlink(for: DXSpot(frequencyHz: 14_074_000, comment: "QO-100")) == nil, "QO: KF → nil")
}

// MARK: QO-100 WB wykrywanie sygnałów
do {
    let n = 922
    func mhzToIndex(_ mhz: Double) -> Double { (mhz - 10490.5) / 9.0 * Double(n) }
    var fft = [UInt16](repeating: 10_000, count: n)
    // widmo DVB-S2: raised cosine (α = 0,25) w mocy liniowej, monitor pokazuje dB (10000 = szum, 1500 na dB)
    func addSignal(_ mhz: Double, srMHz: Double, snrDB: Double) {
        let alpha = 0.25
        for i in 0..<n {
            let f = abs(10490.5 + (Double(i) + 0.5) / Double(n) * 9.0 - mhz) / srMHz
            var rc = 0.0
            if f <= (1 - alpha) / 2 { rc = 1 } else if f <= (1 + alpha) / 2 {
                rc = 0.5 * (1 + cos(.pi / alpha * (f - (1 - alpha) / 2)))
            }
            let p = rc * pow(10, snrDB / 10) + 1
            fft[i] = max(fft[i], UInt16(min(65535, 10_000 + 1500 * 10 * log10(p))))
        }
    }
    addSignal(10491.5, srMHz: 1.5, snrDB: 20)        // beacon 1,5 MS
    addSignal(10497.75, srMHz: 0.333, snrDB: 13)     // 333 kS
    addSignal(10499.25, srMHz: 0.125, snrDB: 10)     // 125 kS
    let found = QO100WBMonitor.detect(fft)
    check(found.count == 3, "WB: trzy sygnały", "\(found.map { ($0.downlink, $0.symbolRate) })")
    if found.count == 3 {
        check(abs(found[0].downlink - 10_491_500_000) < 30_000 && found[0].symbolRate == 1500 && found[0].isBeacon, "WB: beacon",
              "\(found[0].downlink) \(found[0].symbolRate)")
        check(abs(found[1].downlink - 10_497_750_000) < 30_000, "WB: 333 kS częstotliwość", "\(found[1].downlink)")
        check([250, 333].contains(found[1].symbolRate), "WB: 333 kS prędkość", "\(found[1].symbolRate)")
        check(abs(found[2].downlink - 10_499_250_000) < 30_000, "WB: 125 kS częstotliwość", "\(found[2].downlink)")
        check([66, 125].contains(found[2].symbolRate), "WB: 125 kS prędkość", "\(found[2].symbolRate)")
        check(found[1].uplink == found[1].downlink - 8_089_500_000, "WB: uplink")
    }
    check(QO100WBMonitor.detect([UInt16](repeating: 10_000, count: n)).isEmpty, "WB: sam szum → brak sygnałów")
    check(QO100WBMonitor.detect([]).isEmpty, "WB: puste dane")
}

// MARK: ON4KST
do {
    let m = KSTChat.parseChatLine("1432Z DL1ABC Hans> SP5XTF pse sked 144.300", me: "SP5XTF")!
    check(m.time == "1432" && m.sender == "DL1ABC" && m.name == "Hans", "KST: pola linii", "\(m)")
    check(m.text == "SP5XTF pse sked 144.300" && m.mentionsMe && !m.mine, "KST: wzmianka o mnie")
    let mine = KSTChat.parseChatLine("1433Z SP5XTF Tomasz> cq 2m", me: "SP5XTF")!
    check(mine.mine && !mine.mentionsMe, "KST: moja wiadomość")
    let other = KSTChat.parseChatLine("1434Z OK1KZ Pavel> SP5XTFA nie ja, SP5XT też nie", me: "SP5XTF")!
    check(!other.mentionsMe, "KST: podobne znaki to nie wzmianka")
    check(KSTChat.parseChatLine("1435Z G4ABC John> (sp5xtf/p) qrv?", me: "SP5XTF")!.mentionsMe, "KST: wzmianka /P małymi")
    check(KSTChat.parseChatLine("1436Z OE3XYZ > tekst bez imienia", me: "SP5XTF")?.sender == "OE3XYZ", "KST: bez imienia")
    check(KSTChat.parseChatLine("Welcome to ON4KST chat", me: "SP5XTF") == nil, "KST: zwykła linia to nie czat")
    check(KSTChat.isPrompt("1437Z SP5XTF 144/432 MHz chat>", me: "SP5XTF", room: "144/432 MHz"), "KST: znak zachęty")
    check(!KSTChat.isPrompt("1437Z SP5XTF 50/70 MHz chat>", me: "SP5XTF", room: "144/432 MHz"), "KST: zachęta innego pokoju")
    check(KSTChat.parseChatLine("1437Z SP5XTF 144/432 MHz chat>", me: "SP5XTF")?.sender == "SP5XTF",
          "KST: zachęta wygląda jak czat (dlatego sprawdzana pierwsza)")
    let users = KSTChat.parseUsers(["DL1ABC JO62QM Hans 2m/70cm", "(G4XYZ) IO91 away", "OK1KZ jn79", "bad line", "XX ZZ99"], myGrid: "KO02MF")
    check(users.count == 3, "KST: trzy poprawne stacje", "\(users.map(\.call))")
    if users.count == 3 {
        check(users[0].call == "DL1ABC" && users[0].grid == "JO62QM" && users[0].info == "Hans 2m/70cm" && !users[0].away, "KST: stacja 1")
        check(users[1].call == "G4XYZ" && users[1].away, "KST: nieobecny w nawiasie")
        check(users[2].grid == "JN79", "KST: lokator wielkimi")
        let d = users[0].distanceKm ?? 0, b = users[0].bearing ?? 0
        check(d > 500 && d < 560 && b > 260 && b < 290, "KST: odległość/azymut Warszawa→Berlin", "\(Int(d)) km \(Int(b))°")
    }
}

// MARK: Rotor
do {
    check(RotatorController.normalize(-10) == 350 && RotatorController.normalize(370) == 10, "Rotor: normalizacja")
    check(RotatorController.difference(10, 350) == 20 && RotatorController.difference(350, 10) == -20, "Rotor: różnica przez północ")
}

// MARK: Prognoza propagacji
do {
    let waw = Geo.coordinate(fromGrid: "KO02MF")!
    var c = DateComponents(); c.year = 2026; c.month = 12; c.day = 17; c.hour = 12
    var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "UTC")!
    let date = cal.date(from: c)!
    func predict(_ grid: String, sfi: Double = 150, lp: Bool = false, mode: PathPrediction.Mode = .ssb) -> (PathPrediction, [PathPrediction.Hour]) {
        let p = PathPrediction(from: waw, to: Geo.coordinate(fromGrid: grid)!, date: date, ssn: PathPrediction.ssn(fromSFI: sfi),
                               powerW: 100, antennaGainDBi: 2, mode: mode, noise: .rural, longPath: lp)
        return (p, p.compute())
    }
    check(abs(PathPrediction.ssn(fromSFI: 150) - 105) < 3, "Prog: SSN z SFI 150", "\(PathPrediction.ssn(fromSFI: 150))")
    check(PathPrediction.ssn(fromSFI: 60) == 0, "Prog: SSN nie ujemne")
    let (ny, nyH) = predict("FN30AS")
    check(nyH.count == 24, "Prog: 24 godziny")
    check(abs(ny.distanceKm - 6850) < 150, "Prog: dystans do NY", "\(ny.distanceKm)")
    func rel(_ h: [PathPrediction.Hour], _ hour: Int, _ band: String) -> Double { h[hour].cells[band]!.reliability }
    check(rel(nyH, 14, "15m") > rel(nyH, 2, "15m") + 0.2, "Prog: NY 15 m w dzień lepiej niż w nocy")
    check(rel(nyH, 2, "40m") > rel(nyH, 13, "40m"), "Prog: NY 40 m w nocy lepiej niż w dzień")
    check(nyH[13].muf > nyH[3].muf * 1.5, "Prog: MUF w dzień > w nocy", "\(nyH[13].muf) / \(nyH[3].muf)")
    let (_, lowH) = predict("FN30AS", sfi: 75)
    check(lowH[13].muf < nyH[13].muf, "Prog: niższe SFI → niższe MUF")
    check(rel(lowH, 13, "10m") < 0.05, "Prog: 10 m zamknięte przy niskim SFI", "\(rel(lowH, 13, "10m"))")
    let (_, ft8H) = predict("FN30AS", mode: .ft8)
    check(rel(ft8H, 13, "20m") >= rel(nyH, 13, "20m"), "Prog: FT8 ≥ SSB")
    let (lp, lpH) = predict("FN30AS", lp: true)
    check(abs(lp.distanceKm - (40030 - 6850)) < 200 && abs(lp.bearing - (ny.bearing + 180).truncatingRemainder(dividingBy: 360)) < 0.01,
          "Prog: długa droga", "\(lp.distanceKm) \(lp.bearing)")
    check(lpH.allSatisfy { h in h.cells.values.allSatisfy { $0.reliability >= 0 && $0.reliability <= 1 && $0.snr.isFinite } },
          "Prog: wartości skończone 0…1")
    let (_, gH) = predict("IO91WM")
    check(rel(gH, 12, "20m") > 0.6, "Prog: Londyn 20 m w południe otwarte", "\(rel(gH, 12, "20m"))")
    check(rel(gH, 0, "80m") > 0.8, "Prog: Londyn 80 m w nocy", "\(rel(gH, 0, "80m"))")
    // bardzo krótka trasa i antypody - bez NaN
    let (_, nearH) = predict("KO02MG")
    check(nearH.allSatisfy { $0.muf.isFinite && $0.muf > 0 }, "Prog: trasa kilka km bez NaN")
    let (_, farH) = predict("RE78IR")
    check(farH.allSatisfy { $0.muf.isFinite }, "Prog: antypody bez NaN")
    check(PathPrediction.sUnits(-103) == "S9" && PathPrediction.sUnits(-93) == "S9+10" && PathPrediction.sUnits(-127) == "S5"
          && PathPrediction.sUnits(-160) == "<S1", "Prog: skala S", "\(PathPrediction.sUnits(-127))")
}

print("\nTesty: \(passed) OK, \(failed) błędów")
exit(failed == 0 ? 0 : 1)
