import Foundation

var passed = 0, failed = 0
func check(_ ok: Bool, _ name: String) { if ok { passed += 1 } else { failed += 1; print("  BŁĄD: \(name)") } }

// wycinek w formacie cty.dat (układ pól jak w pliku AD1C)
let table = CTYTable(text: """
European Russia:          16:  29:  EU:   53.65:   -41.37:    -4.0:  UA:
    R,U,RA,UA,UB,UC,UD,UE,UF,UG,UH,UI,=R9XYZ/1;
Asiatic Russia:           17:  30:  AS:   55.88:   -84.08:    -7.0:  UA9:
    R0,R8,R9,RA0,RA9,UA0,UA8,UA9;
Kaliningrad:              15:  29:  EU:   54.72:   -20.52:    -3.0:  UA2:
    R2F,RA2,UA2;
Belarus:                  16:  29:  EU:   54.00:   -28.00:    -2.0:  EU:
    EU,EV,EW;
Italy:                    15:  28:  EU:   42.82:   -12.58:    -1.0:  I:
    I;
Sicily:                   15:  28:  EU:   37.50:   -14.00:    -1.0:  *IT9:
    IT9;
Poland:                   15:  28:  EU:   52.28:   -18.67:    -1.0:  SP:
    SN,SO,SP,SQ;
Fed. Rep. of Germany:     14:  28:  EU:   51.00:   -10.00:    -1.0:  DL:
    DA,DK,DL;
England:                  14:  27:  EU:   52.77:     1.47:     0.0:  G:
    G,M,2E;
""")
func hit(_ call: String, _ countries: Set<String> = [], _ calls: String = "") -> Bool {
    CountryFilterRules(countries: countries, calls: calls).matches(call, table: table)
}

// MARK: Kraje
check(hit("UA3ABC", ["UA"]), "Rosja europejska")
check(!hit("UA9ABC", ["UA"]), "Rosja azjatycka to osobny kraj")
check(hit("ua9abc", ["UA", "UA9"]), "małe litery")
check(hit("SP5XTF/UA2", ["UA2"]) && !hit("DL/R1ABC", ["UA"]), "kraj wg miejsca pracy")
check(hit("IT9ABC", ["I"]), "kraj z listy WAE należy do kraju DXCC")
check(!hit("UA3ABC/MM", ["UA"]), "morska - bez kraju")
check(!hit("SP5XTF"), "pusty filtr")
check(!CountryFilterRules(countries: ["UA"]).matches("UA3ABC", table: nil), "bez cty.dat - bez kraju")
check(CountryFilterRules(calls: "UA").matches("UA3ABC", table: nil), "bez cty.dat znaki działają")

// MARK: Znaki i zakresy
check(hit("EU1ABC", [], "EU1") && !hit("EU3ABC", [], "EU1"), "prefiks")
check(hit("UB3ABC", [], "ua - ui") && hit("UI8A", [], "UA–UI") && !hit("UR5ABC", [], "UA-UI"), "zakres UA-UI, odstępy i półpauza")
check(hit("R7ABC", [], "R0-R9") && !hit("RA3ABC", [], "R0-R9"), "zakres R0-R9")
check(hit("R7ABC", [], "R9-R0"), "zakres odwrócony")
check(hit("R1ABC/P", [], "=R1ABC") && !hit("R1ABCD", [], "=R1ABC"), "pojedynczy znak")
check(hit("DL/R1ABC", [], "R1"), "prefiks działa na każdy człon")
check(!hit("SP5XTF/M", [], "M") && !hit("SP5XTF/P", [], "P") && hit("M0ABC", [], "M"), "przyrostek to nie prefiks")
let mixed = CountryFilterRules(calls: "R1*, UA-U, EU1;EU1 #x - =")
check(mixed.patterns == [.prefix("R1"), .prefix("EU1")] , "gwiazdka i powtórka: \(mixed.patterns)")
check(mixed.invalid.contains("UA-U") && !mixed.invalid.isEmpty, "błędne wpisy zgłoszone: \(mixed.invalid)")

// MARK: Lista do wyboru
let entries = CountryFilterEntry.all(in: table)
check(!entries.contains { $0.id == "IT9" } && entries.count == 8, "lista bez krajów WAE")
check(Set(entries.filter { $0.matches("rosja") }.map(\.id)) == ["UA", "UA9", "UA2"], "szukanie po polsku")
check(entries.filter { $0.matches("bialorus") }.map(\.id) == ["EU"], "szukanie bez ogonków")
check(entries.contains { $0.matches("germany") && $0.id == "DL" }, "szukanie po angielsku")

// MARK: Sekwencer
MainActor.assumeIsolated {
    @MainActor func decode(_ text: String, snr: Int = -5) -> FTDecode {
        let info = FTMessageInfo.parse(text)
        var d = FTDecode(slot: Date(timeIntervalSince1970: 1_800_000_000), mode: .ft8, snr: snr, dt: 0, freq: 1000, text: text,
                         info: info, country: "", highlights: [], toMe: info.to == "SP5XTF" || info.rr73To == "SP5XTF")
        d.filtered = FT8Manager.isFiltered(info)
        return d
    }
    @MainActor func manager() -> FT8Manager { let m = FT8Manager(); m.txEnabled = true; return m }
    CountryFilter.shared.rules = CountryFilterRules(countries: ["UA"], calls: "EU1")

    var m = manager()
    m.sequence(after: [decode("SP5XTF UA3ABC KO85", snr: 10)])
    check(m.dxCall.isEmpty && m.nextTx == 5 && m.txEnabled, "po CQ: odfiltrowany wołający pominięty, CQ trwa")
    m.sequence(after: [decode("SP5XTF UA3ABC KO85", snr: 10), decode("SP5XTF EU1AA KO33", snr: 5), decode("SP5XTF DL1ABC JO62", snr: -15)])
    check(m.dxCall == "DL1ABC" && m.nextTx == 1, "po CQ: słabszy, ale dozwolony wołający")

    m = manager(); m.dxCall = "DL1ABC"; m.nextTx = 4
    m.sequence(after: [decode("SP5XTF UA3ABC KO85")])
    check(m.waitingCallers == 0, "odfiltrowany nie liczy się jako następny wołający")
    m.sequence(after: [decode("SP5XTF UA3ABC KO85"), decode("SP5XTF G4ABC IO91")])
    check(m.waitingCallers == 1, "liczy się tylko dozwolony")
    m = manager(); m.stopUnlessCaller = true; m.dxCall = "DL1ABC"
    m.sequence(after: [decode("SP5XTF UA3ABC KO85")])
    check(!m.txEnabled && m.dxCall == "DL1ABC", "Wyłącz TX po 73: koniec, gdy czeka tylko odfiltrowany")
    m = manager(); m.stopUnlessCaller = true; m.dxCall = "DL1ABC"
    m.sequence(after: [decode("SP5XTF UA3ABC KO85"), decode("SP5XTF G4ABC IO91")])
    check(m.txEnabled && m.dxCall == "G4ABC", "po QSO następny dozwolony wołający")

    m = FT8Manager(); m.call(decode("CQ UA3ABC KO85"))
    check(!m.txEnabled && m.dxCall.isEmpty && m.txStatus != nil, "dwuklik na odfiltrowanej stacji nie woła")
    m.call(decode("CQ DL1ABC JO62"))
    check(m.txEnabled && m.dxCall == "DL1ABC", "dwuklik na dozwolonej stacji")

    m = manager(); m.nextTx = 0; m.txMessages[0] = "UA3ABC SP5XTF KO02"; m.prepareTX(for: 0)
    check(!m.txEnabled && m.receiver.prepared.isEmpty && m.txStatus != nil, "znak wpisany ręcznie nie jest nadawany")
    m = manager(); m.nextTx = 5; m.dxCall = "UA3ABC"; m.prepareTX(for: 0)
    check(m.txEnabled && m.receiver.prepared == ["CQ SP5XTF KO02"], "CQ idzie normalnie")

    CountryFilter.shared.rules = CountryFilterRules()
    m = manager(); m.sequence(after: [decode("SP5XTF UA3ABC KO85")])
    check(m.dxCall == "UA3ABC" && m.nextTx == 1, "bez filtra - jak dotąd")

    // MARK: Komunikaty łączone (raport z 29.12: 7Q5MP, bez trybu Hound)
    m = manager(); m.call(decode("CQ 7Q5MP KH67", snr: 0))
    m.sequence(after: [decode("SP5XTF 7Q5MP -18", snr: 3)])
    check(m.nextTx == 2 && m.reportReceived == "-18", "łączone: raport → Tx3")
    m.sequence(after: [decode("JH1XYB RR73; HF5A <7Q5MP> -24")])
    check(m.nextTx == 2 && m.reportReceived == "-18", "łączone: komunikat dla innych nic nie zmienia")
    m.sequence(after: [decode("SP5XTF RR73; JH1XYB <7Q5MP> -10", snr: 3)])
    check(m.nextTx == 4, "łączone: RR73 dla nas → Tx5")
    check(m.reportReceived == "-18", "łączone: raport innej stacji nie zastępuje naszego")
    m = manager(); m.dxCall = "7Q5MP"; m.nextTx = 0
    m.sequence(after: [decode("JH1XYB RR73; SP5XTF <7Q5MP> -12")])
    check(m.nextTx == 2 && m.reportReceived == "-12", "łączone: raport dla nas w drugiej części → Tx3")
    m = manager(); m.dxCall = "7Q5MP"; m.nextTx = 2; m.reportReceived = "-18"
    m.call(decode("SP5XTF RR73; SV1EHA <7Q5MP> -20"))
    check(m.nextTx == 4 && m.reportReceived == "-18", "łączone: dwuklik na RR73 dla nas → Tx5")
    m = manager()
    m.sequence(after: [decode("SP5XTF RR73; SV1EHA <7Q5MP> -20")])
    check(m.dxCall.isEmpty && m.nextTx == 5 && m.waitingCallers == 0, "łączone: po CQ RR73 to nie nowy wołający")
    m.sequence(after: [decode("SV1EHA RR73; SP5XTF <7Q5MP> -20")])
    check(m.dxCall == "7Q5MP" && m.nextTx == 2, "łączone: po CQ raport dla nas to wołający")

    // MARK: Hound - wyłączonego nadawania program sam nie włącza
    @MainActor func hound() -> FT8Manager {
        let m = FT8Manager(); m.houndMode = true
        m.call(decode("CQ 7Q5MP KH67", snr: 0))
        return m
    }
    m = hound()
    check(m.txEnabled && m.nextTx == 0 && m.txFreq >= 1000, "Hound: dwuklik na Foxie woła Tx1")
    m.sequence(after: [decode("JH1XYB RR73; SP5XTF <7Q5MP> -12")])
    check(m.txEnabled && m.nextTx == 2 && m.reportReceived == "-12", "Hound: przy włączonym TX raport od Foxa → Tx3")
    m = hound(); m.txEnabled = false                           // „Zatrzymaj”
    m.sequence(after: [decode("JH1XYB RR73; SP5XTF <7Q5MP> -12")])
    check(!m.txEnabled, "Hound: po Zatrzymaj raport od Foxa (łączony) nie włącza nadawania")
    m.sequence(after: [decode("SP5XTF 7Q5MP -15")])
    check(!m.txEnabled, "Hound: po Zatrzymaj kolejny raport też nie włącza nadawania")
    check(m.nextTx == 2 && m.reportReceived == "-15" && m.txStatus?.contains("Włącz TX") == true, "Hound: Tx3 czeka na Włącz TX")
    m.txEnabled = true; m.prepareTX(for: 0)
    check(m.receiver.prepared == ["7Q5MP SP5XTF R-05"], "Hound: Włącz TX wysyła R+raport")
    m = hound(); m.sequence(after: [decode("SP5XTF 7Q5MP -15")]); m.txEnabled = false
    m.sequence(after: [decode("SP5XTF RR73; JH1XYB <7Q5MP> -10")])
    check(m.logged == ["7Q5MP"] && !m.txEnabled, "Hound: RR73 po Zatrzymaj zapisuje QSO, bez nadawania")
    m = hound(); m.txEnabled = false; m.txArmed = false
    m.sequence(after: [decode("SP5XTF 7Q5MP -15")])
    check(!m.txEnabled && m.txStatus?.contains("Odblokuj TX") == true, "Hound: bez „Odblokuj TX” podpowiedź zamiast nadawania")

    // odległość na listach: w odebranych do nadawcy, w naszych nadanych do adresata
    @MainActor func sent(_ text: String) -> (call: String, grid: String?)? {
        var d = decode(text); d.isTX = true
        return FT8Manager.distanceStation(of: d)
    }
    let received = FT8Manager.distanceStation(of: decode("SP5XTF OD5JL KM73"))
    check(received?.call == "OD5JL" && received?.grid == "KM73", "odległość: odebrany - nadawca i jego lokator")
    check(sent("OD5JL SP5XTF R+16")?.call == "OD5JL", "odległość: nadany - adresat")
    let first = sent("OD5JL SP5XTF KO02")
    check(first?.call == "OD5JL" && first?.grid == nil, "odległość: nadany - nie nasz lokator")
    check(sent("CQ SP5XTF KO02") == nil, "odległość: nasze CQ - bez odległości")
}

print("  filtr krajów: \(passed) OK, \(failed) błędów")
exit(failed == 0 ? 0 : 1)
