import Foundation

/// Zawody z wbudowaną punktacją. Reguły sprawdzone z regulaminami: CQ WPX 2025 (cqwpx.com), SP DX Contest
/// 2023-2024 (PZK), IARU HF (ARRL, wersja 1.21), ARRL DX; CQ WW wg regulaminu CQ. Logika sprawdzona
/// prototypem (52 testy). Zawody RTTY, CQ 160, ARRL RTTY, OK/OM, LZ, SAC, PACC, HA DX i PGA-TEST wg regulaminów 2026
/// (testy: Tests/Linux/contest). Przed zawodami warto sprawdzić aktualny regulamin (link w opisie zawodów).
enum ContestKind: String, CaseIterable, Identifiable, Codable {
    case cqww, cqwpx, iaru, spdx, arrldx, generic
    /// Cotygodniowe mini-zawody CW (godzina, wymiana z imieniem albo RST + numer).
    case cwt, sst, mst, ttc
    case cqwwrtty, wpxrtty, cq160, arrlrtty, spdxrtty, okom, lz, sac, pacc, hadx, pga
    case rdxc, cqm, raem
    var id: String { rawValue }

    var isWeekly: Bool { [.cwt, .sst, .mst, .ttc].contains(self) }
    /// Wymiana z imieniem (CWT, SST, MST) - bez RST.
    var hasName: Bool { [.cwt, .sst, .mst].contains(self) }
    var hasRST: Bool { !hasName && self != .raem }
    /// Emisje do wyboru przy nowych zawodach (mini-zawody: tylko CW).
    var modes: [ContestMode] {
        switch self {
        case .cwt, .sst, .mst, .ttc, .raem: return [.cw]
        case .cqwwrtty, .wpxrtty, .arrlrtty, .spdxrtty: return [.rtty]      // RTTY ma osobne reguły
        case .cqww, .cqwpx, .arrldx, .cq160, .okom, .sac: return [.cw, .ssb]
        case .iaru, .spdx, .lz, .pacc, .hadx, .pga, .rdxc, .cqm: return [.cw, .ssb, .mixed]
        case .generic: return ContestMode.allCases
        }
    }

    var name: String {
        switch self {
        case .cqww: return "CQ World Wide DX"
        case .cqwpx: return "CQ WPX"
        case .iaru: return "IARU HF World Championship"
        case .spdx: return "SP DX Contest"
        case .arrldx: return "ARRL International DX"
        case .generic: return L("Zawody ogólne (RST + numer)")
        case .cwt: return "CWops Test (CWT)"
        case .sst: return "K1USN Slow Speed Test (SST)"
        case .mst: return "ICWC Medium Speed Test (MST)"
        case .ttc: return "Tuesday's Telegraphy Contest (TTC)"
        case .cqwwrtty: return "CQ World Wide RTTY"
        case .wpxrtty: return "CQ WPX RTTY"
        case .cq160: return "CQ World Wide 160 m"
        case .arrlrtty: return "ARRL RTTY Roundup"
        case .spdxrtty: return "SP DX RTTY Contest"
        case .okom: return "OK/OM DX Contest"
        case .lz: return "LZ DX Contest"
        case .sac: return "Scandinavian Activity Contest (SAC)"
        case .pacc: return "PACC"
        case .hadx: return "HA DX Contest"
        case .pga: return "PGA-TEST"
        case .rdxc: return "Russian DX Contest (RDXC)"
        case .cqm: return "CQ-M International DX"
        case .raem: return "RAEM Contest"
        }
    }

    var rulesURL: URL? {
        switch self {
        case .cqww: return URL(string: "https://www.cqww.com/rules.htm")
        case .cqwpx: return URL(string: "https://www.cqwpx.com/rules.htm")
        case .iaru: return URL(string: "https://www.arrl.org/iaru-hf-world-championship")
        case .spdx: return URL(string: "https://spdxcontest.pzk.org.pl")
        case .arrldx: return URL(string: "https://www.arrl.org/arrl-dx")
        case .generic: return nil
        case .cwt: return URL(string: "https://cwops.org/cwops-tests/")
        case .sst: return URL(string: "https://www.k1usn.com/sst.html")
        case .mst: return URL(string: "https://internationalcwcouncil.org/mst-contest")
        case .ttc: return URL(string: "https://spcwc.pl/ttc/rules/pl")
        case .cqwwrtty: return URL(string: "https://cqwwrtty.com/rules.htm")
        case .wpxrtty: return URL(string: "https://cqwpxrtty.com/rules.htm")
        case .cq160: return URL(string: "https://www.cq160.com/rules.htm")
        case .arrlrtty: return URL(string: "https://www.arrl.org/rtty-roundup")
        case .spdxrtty: return URL(string: "https://pkrvg.org/strona,spdxrtty.html")
        case .okom: return URL(string: "https://okomdx.crk.cz/index.php?page=CW-rules-english")
        case .lz: return URL(string: "https://lzdx.bfra.bg/rulesen.html")
        case .sac: return URL(string: "https://www.sactest.net/blog/scandinavian-activity-contest-2026-rules/")
        case .pacc: return URL(string: "https://veron.nl/vereniging/commissies-en-werkgroepen/traffic-bureau/hf-contesten/pacc-contest")
        case .hadx: return URL(string: "https://ha-dx.com/en/contest-rules")
        case .pga: return URL(string: "https://pga-zawody.pzk.pl/articles.php?article_id=20")
        case .rdxc: return URL(string: "https://www.rdxc.org/rules_eng")
        case .cqm: return URL(string: "https://cqm.srr.ru/rules-en/")
        case .raem: return URL(string: "https://raem.srr.ru/rules/")
        }
    }

    /// Opis: termin, wymiana, punktacja (wyświetlany w oknie zawodów).
    var summary: String {
        switch self {
        case .cqww:
            return L("Ostatni pełny weekend października (SSB) i listopada (CW), 00:00-23:59 UTC niedzieli. Wymiana: RST + strefa CQ. Punkty: inny kontynent 3, ten sam kontynent 1 (Ameryka Płn. 2), własny kraj 0. Mnożniki: strefy CQ i kraje (DXCC + WAE) na każdym paśmie.")
        case .cqwpx:
            return L("SSB: koniec marca, CW: koniec maja. Wymiana: RST + numer od 001. Punkty: inny kontynent 3 (6 na 40/80/160 m), ten sam kontynent 1 (2), własny kraj 1. Mnożnik: różne prefiksy, raz w całych zawodach.")
        case .iaru:
            return L("Drugi pełny weekend lipca, 12:00-12:00 UTC, CW i SSB. Wymiana: RST + strefa ITU (stacje HQ: skrót organizacji). Punkty: własna strefa i stacje HQ 1, ten sam kontynent 3, inny kontynent 5. Mnożniki: strefy ITU i stacje HQ na każdym paśmie.")
        case .spdx:
            return L("Pierwszy pełny weekend kwietnia, 15:00 UTC sob. - 14:59 UTC niedz., CW i SSB. SP: RST + litera województwa; zagraniczne: RST + numer. Punkty SP: poza Europą 3, Europa 1, SP-SP 0; zagraniczne: 3 za stację SP. Mnożniki SP: kraje DXCC na każdym paśmie; zagraniczne: województwa na każdym paśmie.")
        case .arrldx:
            return L("CW: 3. weekend lutego, SSB: 1. weekend marca. Stacje DX pracują tylko z W/VE. Wymiana: W/VE - RST + stan/prowincja; DX - RST + moc. Punkty: 3 za łączność. Mnożniki: DX - stany i prowincje na każdym paśmie; W/VE - kraje DXCC na każdym paśmie.")
        case .generic:
            return L("Dowolne zawody z wymianą RST + numer. Punkty: 1 za łączność. Mnożniki: kraje DXCC na każdym paśmie.")
        case .cwt:
            return L("Co tydzień po 60 min: środa 13:00 i 19:00 UTC, czwartek 03:00 i 07:00 UTC, CW. Wymiana: imię + numer CWops (nie-członkowie: imię + stan / prowincja / prefiks kraju, np. SP). Punkty: 1 za łączność, stacja raz na pasmo. Mnożnik: różne znaki w sesji. Wynik zgłasza się na 3830scores.com (bez logu).")
        case .sst:
            return L("Co tydzień po 60 min: piątek 20:00 UTC i poniedziałek 00:00 UTC, CW do 20 WPM. Wymiana: imię + stan / prowincja / kraj (np. SP). Punkty: 1 za łączność, stacja raz na pasmo. Mnożniki: stany, prowincje i kraje, raz w sesji. Wynik na 3830scores.com.")
        case .mst:
            return L("Co tydzień po 60 min: poniedziałek 13:00 i 19:00 UTC, wtorek 03:00 UTC, CW do ok. 25 WPM. Wymiana: imię + numer kolejny od 1. Punkty: 1 za łączność, stacja raz na pasmo. Mnożnik: różne znaki w sesji. Wynik na 3830scores.com.")
        case .ttc:
            return L("Każdy wtorek 19:30-20:29 UTC, 4 etapy po 15 min. 80 m (3520-3555 kHz) i 40 m (7010-7040 kHz), CW. Wymiana: RST + numer od 001, ciągły przez całą rundę. Ta sama stacja raz na pasmo w każdym etapie (do 8 QSO). Punkty: 1 za łączność. Mnożnik: różne znaki. Log Cabrillo do środy 16:00 UTC na spcwc.pl/upload.")
        case .cqwwrtty:
            return L("Ostatni pełny weekend września, 00:00-23:59 UTC niedzieli, 80-10 m. Wymiana: RST + strefa CQ (USA i Kanada także stan / prowincja, np. 04 ON). Punkty: inny kontynent 3, ten sam kontynent 2, własny kraj 1. Mnożniki na każdym paśmie: strefy CQ, kraje (DXCC + WAE), stany i prowincje.")
        case .wpxrtty:
            return L("Drugi pełny weekend lutego, 00:00-23:59 UTC niedzieli, 80-10 m. Wymiana: RST + numer od 001. Punkty: inny kontynent 3, ten sam kontynent 2, własny kraj 1; na 80 i 40 m podwójnie. Mnożnik: różne prefiksy, raz w całych zawodach.")
        case .cq160:
            return L("CW: ostatni pełny weekend stycznia, SSB: ostatni piątek lutego, od piątku 22:00 do niedzieli 22:00 UTC, tylko 160 m. Wymiana: RST + strefa CQ (USA i Kanada: stan / prowincja). Punkty: własny kraj 2, ten sam kontynent 5, inny kontynent 10. Mnożniki: kraje (DXCC + WAE), stany i prowincje.")
        case .arrlrtty:
            return L("Pierwszy pełny weekend stycznia (nie 1 stycznia), sob. 18:00 - niedz. 23:59 UTC, 80-10 m, RTTY. Wymiana: DX - RST + numer; W/VE - RST + stan / prowincja. Punkty: 1 za łączność. Mnożniki: kraje DXCC, stany i prowincje, raz w całych zawodach.")
        case .spdxrtty:
            return L("Czwarty pełny weekend kwietnia, 12:00-12:00 UTC, 80-10 m. Wymiana: SP - RST + skrót powiatu (2 litery); zagraniczne - RST + numer. Punkty: własny kraj 2, ten sam kontynent 5, inny kontynent 10, UA i EW 0. Mnożniki: kraje DXCC i powiaty na każdym paśmie; suma razy liczba kontynentów (do 6).")
        case .okom:
            return L("SSB: drugi weekend kwietnia, CW: drugi pełny weekend listopada, 12:00-11:59 UTC. Wymiana: RST + numer; stacje OK/OM - RST + skrót powiatu. Punkty: OK/OM 10, własny kraj 1, ten sam kontynent 3, inny kontynent 5. Mnożniki na każdym paśmie: powiaty OK/OM i kraje (DXCC + WAE).")
        case .lz:
            return L("Trzeci pełny weekend listopada, 12:00-11:59 UTC, 80-10 m, CW i SSB. Wymiana: RST + strefa ITU (Polska: 28); stacje LZ - RST + okręg (2 litery). Punkty: LZ 10, inny kontynent 3, ten sam kontynent 1. Mnożniki na każdym paśmie: strefy ITU i okręgi LZ.")
        case .sac:
            return L("CW: trzeci weekend września, SSB: drugi weekend października, 12:00-11:59 UTC, 80-10 m. Pracuje się tylko ze Skandynawią. Wymiana: RST + numer od 001. Punkty (stacje z Europy): 1 za łączność. Mnożniki: okręgi (cyfra w znaku) każdego kraju skandynawskiego na każdym paśmie.")
        case .pacc:
            return L("Drugi pełny weekend lutego, 12:00-12:00 UTC, CW i SSB. Pracuje się tylko ze stacjami holenderskimi. Wymiana: RST + numer; stacje PA - RST + prowincja. Punkty: 1 za łączność. Mnożniki: 12 prowincji na każdym paśmie i każdą emisją.")
        case .hadx:
            return L("Trzeci pełny weekend stycznia, 12:00-12:00 UTC, CW i SSB. Wymiana: RST + numer; stacje HA - RST + skrót komitatu. Punkty: HA 10, ten sam kontynent 2, inny kontynent 5. Mnożniki na każdym paśmie: kraje (DXCC + WAE, bez HA) i komitaty.")
        case .pga:
            return L("Druga sobota miesiąca, 80 m: listopad-marzec 07:00-07:59 UTC, kwiecień-październik 06:00-06:59 UTC. Wymiana: RST + numer i skrót gminy PGA razem, np. 599 001EL09. Punkty: 1 za łączność, stacja raz każdą emisją. Bez mnożnika. Log Cabrillo w ciągu 48 godzin.")
        case .rdxc:
            return L("Trzeci pełny weekend marca, 12:00-11:59 UTC, CW i SSB. Wymiana: RST + numer; stacje rosyjskie - RST + skrót obwodu (2 litery). Punkty: Rosja 10, własny kraj 2, ten sam kontynent 3, inny kontynent 5. Mnożniki na każdym paśmie: kraje (DXCC + WAE) i obwody.")
        case .cqm:
            return L("Drugi pełny weekend maja, 12:00-11:59 UTC, CW i SSB. Wymiana: RST + numer od 001. Punkty: ten sam kontynent 2 (Europa i Azja liczą się jako jeden), inny kontynent 3. Mnożniki na każdym paśmie: kraje z listy R-150-S (DXCC i republiki rosyjskie, rozpoznawane ze znaku; wysp program nie rozpoznaje).")
        case .raem:
            return L("Niedziela czwartego pełnego weekendu grudnia, 00:00-11:59 UTC, 80-10 m, CW. Wymiana bez RST: numer i współrzędne w pełnych stopniach, np. 001 52N21O (O = wschód, W = zachód). Punkty: 50 za łączność + 1 za każdy stopień różnicy szerokości i długości, stacja polarna (od 66°) +100, stacja RAEM +300. Bez mnożnika.")
        }
    }

    var bands: [String] {
        switch self {
        case .ttc: return ["80m", "40m"]
        case .cq160: return ["160m"]
        case .pga: return ["80m"]
        case .cqwwrtty, .wpxrtty, .arrlrtty, .spdxrtty, .lz, .sac, .raem: return ["80m", "40m", "20m", "15m", "10m"]
        default: return ["160m", "80m", "40m", "20m", "15m", "10m"]
        }
    }

    /// Kraje organizatora (prefiksy główne z cty.dat), dla których regulamin ma inną punktację niż dla reszty świata.
    var hostPrefixes: Set<String> {
        switch self {
        case .okom: return ["OK", "OM"]
        case .lz: return ["LZ"]
        case .sac: return ["JW", "JX", "LA", "OH", "OH0", "OJ0", "OX", "OY", "OZ", "SM", "TF"]
        case .pacc: return ["PA"]
        case .hadx: return ["HA"]
        case .rdxc: return ["UA", "UA2", "UA9"]
        default: return []
        }
    }

    /// Wynik bez mnożnika (suma punktów).
    var usesMultipliers: Bool { self != .pga && self != .raem }

    /// Nazwa zawodów w nagłówku Cabrillo i polu ADIF CONTEST_ID.
    func cabrilloName(mode: ContestMode) -> String {
        switch self {
        case .cqww: return mode == .cw ? "CQ-WW-CW" : mode == .rtty ? "CQ-WW-RTTY" : "CQ-WW-SSB"
        case .cqwpx: return mode == .cw ? "CQ-WPX-CW" : mode == .rtty ? "CQ-WPX-RTTY" : "CQ-WPX-SSB"
        case .iaru: return "IARU-HF"
        case .spdx: return "SPDX"
        case .arrldx: return mode == .cw ? "ARRL-DX-CW" : "ARRL-DX-SSB"
        case .generic: return "DX"
        case .cwt: return "CWOPS-CWT"
        case .sst: return "K1USN-SST"
        case .mst: return "ICWC-MST"
        case .ttc: return "TTC-SPCWC"
        case .cqwwrtty: return "CQ-WW-RTTY"
        case .wpxrtty: return "CQ-WPX-RTTY"
        case .cq160: return mode == .ssb ? "CQ-160-SSB" : "CQ-160-CW"
        case .arrlrtty: return "ARRL-RTTY"
        case .spdxrtty: return "SPDX-RTTY"
        case .okom: return "OK-OM-DX"
        case .lz: return "LZ-DX"
        case .sac: return mode == .ssb ? "SAC-SSB" : "SAC-CW"
        case .pacc: return "PACC"
        case .hadx: return "HA-DX"
        case .pga: return "PGA-TEST"
        case .rdxc: return "RDXC"
        case .cqm: return "CQ-M"
        case .raem: return "RAEM"
        }
    }

    /// Ta sama stacja: raz na pasmo (zawody jednej emisji) albo raz na pasmo i emisję (CW + SSB).
    var dupePerMode: Bool { [.iaru, .spdx, .generic, .lz, .pacc, .hadx, .pga, .rdxc, .cqm].contains(self) }
}

enum ContestMode: String, CaseIterable, Identifiable, Codable {
    case cw = "CW", ssb = "SSB", rtty = "RTTY", mixed = "MIXED"
    var id: String { rawValue }
    var defaultRST: String { self == .ssb ? "59" : "599" }
    var cabrilloCategory: String { self == .ssb ? "SSB" : rawValue }
}

/// Rola stacji w zawodach z dwiema stronami (wykrywana z mojego znaku).
/// `host` - stacja z kraju organizatora (OK/OM, LZ, SAC, PACC, HA DX): nadaje okręg zamiast numeru.
enum ContestRole { case normal, spStation, spForeign, arrlWVE, arrlDX, host }

/// Sesja zawodów: wybór zawodów, emisja, moja wymiana, nagłówek Cabrillo. QSO sesji są w głównym dzienniku
/// (pole APP_FT710CONTROL_SESSION), wymiany w standardowych polach ADIF (CONTEST_ID, STX, SRX, *_STRING).
struct ContestSession: Codable, Identifiable, Equatable {
    var id = UUID()
    var kind: ContestKind = .cqww
    var mode: ContestMode = .cw
    var started = Date()
    /// Moja stała wymiana (strefa, województwo, moc, stan) - pusta, gdy nadaję numer.
    var myExchange = ""
    // nagłówek Cabrillo
    var categoryOperator = "SINGLE-OP"
    var categoryBand = "ALL"
    var categoryPower = "LOW"
    var categoryAssisted = "NON-ASSISTED"
    var categoryTransmitter = "ONE"
    var club = ""
    var operators = ""
    var email = ""
    var address = ""
    var soapbox = ""
    var contestNameOverride = ""

    var cabrilloName: String {
        contestNameOverride.isEmpty ? kind.cabrilloName(mode: mode) : contestNameOverride
    }
}

/// Jedna łączność z punktu widzenia punktacji.
struct ContestQSOInfo {
    let call: String
    let band: String
    let mode: String            // CW / SSB / RTTY (grupa emisji)
    let exchange: String        // wymiana odebrana (bez RST; przy wymianie z imieniem - bez imienia)
    var time = Date()           // TTC: etap (15 min)
}

/// Ocena łączności przed zapisem: dubel, punkty, nowe mnożniki.
struct ContestEvaluation {
    var match: CTYMatch?
    var dupe = false
    var points = 0
    var newMultipliers: [String] = []
    var note: String?           // np. „stacje DX pracują tylko z W/VE”
}

struct ContestScore: Equatable {
    struct BandLine: Equatable { var band: String; var qsos = 0; var points = 0; var mults = 0 }
    var qsos = 0
    var dupes = 0
    var points = 0
    var multipliers = 0
    /// Zawody z mnożnikiem (PGA-TEST: sama suma punktów).
    var usesMultipliers = true
    /// Dodatkowy mnożnik całego wyniku (SP DX RTTY: liczba kontynentów).
    var factor = 1
    /// Uczestnik zza koła podbiegunowego (RAEM): wynik × 1,1.
    var polar = false
    var total: Int { points * (usesMultipliers ? multipliers : 1) * factor * (polar ? 11 : 10) / 10 }
    var bands: [BandLine] = []
}

enum ContestEngine {
    static let lowBands: Set<String> = ["160m", "80m", "40m"]
    static let polishProvinces: Set<String> = ["B", "C", "D", "F", "G", "J", "K", "L", "M", "O", "P", "R", "S", "U", "W", "Z"]

    static func role(kind: ContestKind, me: CTYMatch?) -> ContestRole {
        guard let me else { return .normal }
        switch kind {
        case .spdx, .spdxrtty, .pga: return me.entity.prefix == "SP" ? .spStation : .spForeign
        case .okom, .lz, .sac, .pacc, .hadx, .rdxc:
            return kind.hostPrefixes.contains(CTYTable.dxccKey(me)) ? .host : .normal
        case .arrldx, .arrlrtty: return ["K", "VE"].contains(me.entity.prefix) ? .arrlWVE : .arrlDX
        default: return .normal
        }
    }

    /// Czy moja wymiana to numer kolejny (zamiast stałego tekstu).
    static func sendsSerial(kind: ContestKind, role: ContestRole) -> Bool {
        switch kind {
        case .cqwpx, .generic, .mst, .ttc, .wpxrtty, .sac, .pga, .cqm, .raem: return true
        case .okom, .pacc, .hadx, .rdxc: return role != .host
        case .arrlrtty: return role != .arrlWVE
        case .spdx, .spdxrtty: return role == .spForeign
        default: return false
        }
    }

    /// Czy odbierana wymiana to zawsze numer kolejny (sprawdzany przy zapisie).
    static func receivesSerial(kind: ContestKind, role: ContestRole) -> Bool {
        switch kind {
        case .cqwpx, .generic, .mst, .ttc, .wpxrtty, .sac, .cqm: return true
        case .spdx: return role == .spStation
        case .pacc: return role == .host
        default: return false
        }
    }

    /// Co odbieramy - opis pola wymiany.
    static func receivedLabel(kind: ContestKind, role: ContestRole) -> String {
        switch kind {
        case .cqww: return L("Strefa CQ")
        case .cqwpx, .generic, .mst, .ttc, .wpxrtty, .sac, .cqm: return L("Numer")
        case .cqwwrtty: return L("Strefa CQ + stan")
        case .cq160: return L("Strefa CQ / stan")
        case .arrlrtty: return L("Numer / stan")
        case .spdxrtty: return L("Numer / powiat")
        case .okom: return L("Numer / powiat OK-OM")
        case .lz: return L("Strefa ITU / okręg LZ")
        case .pacc: return role == .host ? L("Numer") : L("Prowincja")
        case .hadx: return L("Numer / komitat")
        case .pga: return L("Numer + PGA")
        case .rdxc: return L("Numer / obwód")
        case .raem: return L("Numer i współrzędne")
        case .cwt: return L("Nr CWops / stan / kraj")
        case .sst: return L("Stan / prowincja / kraj")
        case .iaru: return L("Strefa ITU / HQ")
        case .spdx: return role == .spStation ? L("Numer") : L("Województwo")
        case .arrldx: return role == .arrlDX ? L("Stan / prowincja") : L("Moc")
        }
    }

    /// Podpowiedź wymiany odebranej z bazy krajów (strefa CQ / ITU).
    static func suggestedExchange(kind: ContestKind, other: CTYMatch?) -> String {
        guard let other else { return "" }
        switch kind {
        case .cqww, .cqwwrtty: return String(other.cqZone)
        case .cq160: return ["K", "VE"].contains(other.entity.prefix) ? "" : String(other.cqZone)
        case .iaru: return String(other.ituZone)
        case .lz: return other.entity.prefix == "LZ" ? "" : String(other.ituZone)
        case .sst, .cwt:
            // stacje spoza USA i Kanady nadają prefiks kraju (stany i prowincje trzeba odebrać)
            return ["K", "VE"].contains(other.entity.prefix) ? "" : other.entity.prefix
        default: return ""
        }
    }

    /// Domyślna moja wymiana (strefa z bazy krajów; województwo/moc/stan - do wpisania).
    static func defaultMyExchange(kind: ContestKind, me: CTYMatch?) -> String {
        guard let me else { return "" }
        switch kind {
        case .cqww, .cqwwrtty: return String(format: "%02d", me.cqZone)
        case .cq160: return ["K", "VE"].contains(me.entity.prefix) ? "" : String(format: "%02d", me.cqZone)
        case .iaru: return String(me.ituZone)
        case .lz: return me.entity.prefix == "LZ" ? "" : String(me.ituZone)
        case .arrldx: return role(kind: kind, me: me) == .arrlDX ? "100" : ""
        default: return ""
        }
    }

    /// Prefiks WPX wg regulaminu 2025 (przykłady z regulaminu sprawdzone testem).
    static func wpxPrefix(_ rawCall: String) -> String {
        let ignore: Set<String> = ["P", "M", "MM", "AM", "QRP", "A", "E", "J"]
        var parts = rawCall.uppercased().split(separator: "/").map(String.init)
        guard !parts.isEmpty else { return "" }
        parts = [parts[0]] + parts.dropFirst().filter { !ignore.contains($0) }
        if parts.count >= 2 {
            let a = parts[0], b = parts[1]
            if b.count == 1, b.first!.isNumber {                                   // W1ABC/4 -> W4ABC -> W4
                return singlePrefix(CTYTable.replacingAreaDigit(a, with: b))
            }
            let portable = a.count < b.count ? a : b                               // dopisek przenośny = prefiks
            if !portable.contains(where: { $0.isNumber }) { return String(portable.prefix(2)) + "0" }   // PA/N8BJQ -> PA0
            let last = portable.lastIndex(where: { $0.isNumber })!
            return String(portable[...last])
        }
        return singlePrefix(parts[0])
    }

    /// Prefiks zwykłego znaku: do ostatniej cyfry, po której są już tylko litery (3Z9A -> 3Z9, LY1000A -> LY1000);
    /// znak bez cyfry -> dwie litery + 0 (XEFTJW -> XE0).
    private static func singlePrefix(_ call: String) -> String {
        guard let last = call.lastIndex(where: { $0.isNumber }) else { return String(call.prefix(2)) + "0" }
        let rest = call[call.index(after: last)...]
        return !rest.isEmpty && rest.allSatisfy({ $0.isLetter }) ? String(call[...last]) : call
    }

    /// Punkty za łączność.
    static func points(kind: ContestKind, role: ContestRole, me: CTYMatch, other: CTYMatch, band: String, exchange: String,
                       call: String = "", myExchange: String = "") -> Int {
        let sameEntity = other.entity === me.entity
        let sameContinent = other.continent == me.continent
        let low = lowBands.contains(band)
        let fromHost = kind.hostPrefixes.contains(CTYTable.dxccKey(other))
        guard kind == .generic || kind.bands.contains(band) else { return 0 }       // pasmo spoza zawodów
        switch kind {
        case .cqww:
            if sameEntity { return 0 }
            if other.continent != me.continent { return 3 }
            return me.continent == "NA" ? 2 : 1
        case .cqwpx:
            if sameEntity { return 1 }
            if other.continent != me.continent { return low ? 6 : 3 }
            if me.continent == "NA" { return low ? 4 : 2 }
            return low ? 2 : 1
        case .iaru:
            guard let zone = Int(exchange) else { return 1 }                        // HQ / przedstawiciel IARU
            if zone == me.ituZone { return 1 }
            return other.continent != me.continent ? 5 : 3
        case .spdx:
            if role == .spStation {
                if other.entity.prefix == "SP" { return 0 }
                return other.continent == "EU" ? 1 : 3
            }
            return other.entity.prefix == "SP" ? 3 : 0
        case .arrldx:
            let otherWVE = ["K", "VE"].contains(other.entity.prefix)
            return (role == .arrlDX) == otherWVE ? 3 : 0
        case .generic, .cwt, .sst, .mst:
            return 1
        case .ttc:
            return 1
        case .cqwwrtty:
            return sameEntity ? 1 : sameContinent ? 2 : 3
        case .wpxrtty:
            return (sameEntity ? 1 : sameContinent ? 2 : 3) * (low ? 2 : 1)
        case .cq160:
            return sameEntity ? 2 : sameContinent ? 5 : 10
        case .arrlrtty, .pga:
            return 1
        case .spdxrtty:
            if notScoredInSPDXRTTY.contains(other.entity.prefix) { return 0 }
            return sameEntity ? 2 : sameContinent ? 5 : 10
        case .okom:
            if fromHost { return 10 }
            return sameEntity ? 1 : sameContinent ? 3 : 5
        case .lz:
            if fromHost, role != .host { return 10 }
            return sameContinent ? 1 : 3
        case .sac, .pacc:
            return fromHost ? 1 : 0
        case .hadx:
            return fromHost ? 10 : sameContinent ? 2 : 5
        case .rdxc:
            if fromHost { return role != .host ? 10 : sameContinent ? 2 : 5 }
            return sameEntity ? 2 : sameContinent ? 3 : 5
        case .cqm:
            let eurasia: Set<String> = ["EU", "AS"]
            return sameContinent || (eurasia.contains(me.continent) && eurasia.contains(other.continent)) ? 2 : 3
        case .raem:
            guard let there = coordinates(exchange) else { return 0 }
            var result = 50 + (abs(there.latitude) >= 66 ? 100 : 0) + (call.uppercased() == "RAEM" ? 300 : 0)
            if let here = coordinates(myExchange) {
                let longitude = abs(here.longitude - there.longitude)
                result += abs(here.latitude - there.latitude) + min(longitude, 360 - longitude)      // krótszą drogą
            }
            return result
        }
    }

    /// Klucze mnożników łączności (z pasmem, gdy liczone na pasmo) i ich czytelne opisy.
    static func multipliers(kind: ContestKind, role: ContestRole, other: CTYMatch, call: String, band: String,
                            exchange: String, mode: String = "") -> [(key: String, label: String)] {
        let exch = exchange.uppercased().trimmingCharacters(in: .whitespaces)
        guard kind == .generic || kind.bands.contains(band) else { return [] }
        let fromWVE = ["K", "VE"].contains(other.entity.prefix)
        let fromHost = kind.hostPrefixes.contains(CTYTable.dxccKey(other))
        let area = isArea(exch) ? exch : nil                                         // stan, powiat, okręg (nie numer)
        let country = (key: "\(band)|C|\(other.entity.prefix)", label: other.entity.name)      // DXCC + WAE
        switch kind {
        case .cqww:
            let zone = Int(exch) ?? other.cqZone
            return [("\(band)|C|\(other.entity.prefix)", other.entity.name), ("\(band)|Z|\(zone)", L("strefa {1}", zone))]
        case .cqwpx:
            let prefix = wpxPrefix(call)
            return [("P|\(prefix)", L("prefiks {1}", prefix))]
        case .iaru:
            if let zone = Int(exch) { return [("\(band)|Z|\(zone)", L("strefa ITU {1}", zone))] }
            return exch.isEmpty ? [] : [("\(band)|H|\(exch)", "HQ \(exch)")]
        case .spdx:
            if role == .spStation {
                guard other.entity.prefix != "SP" else { return [] }
                let key = CTYTable.dxccKey(other)
                return [("\(band)|D|\(key)", other.entity.name)]
            }
            guard other.entity.prefix == "SP", polishProvinces.contains(exch) else { return [] }
            return [("\(band)|W|\(exch)", L("województwo {1}", exch))]
        case .arrldx:
            if role == .arrlDX {
                guard ["K", "VE"].contains(other.entity.prefix), !exch.isEmpty else { return [] }
                return [("\(band)|S|\(exch)", exch)]
            }
            guard !["K", "VE"].contains(other.entity.prefix) else { return [] }
            return [("\(band)|D|\(CTYTable.dxccKey(other))", other.entity.name)]
        case .generic:
            return [("\(band)|D|\(CTYTable.dxccKey(other))", other.entity.name)]
        case .cwt, .mst, .ttc:
            let c = call.uppercased()
            return [("C|\(c)", c)]                                                  // różne znaki, raz w sesji
        case .sst:
            if !exch.isEmpty { return [("S|\(exch)", exch)] }                       // stan / prowincja / kraj, raz
            return [("S|\(other.entity.prefix)", other.entity.name)]
        case .cqwwrtty:
            let parts = exch.split(separator: " ").map(String.init)
            let zone = parts.first.flatMap { Int($0) } ?? other.cqZone
            var result = [country, ("\(band)|Z|\(zone)", L("strefa {1}", zone))]
            if fromWVE, let state = parts.last, isArea(state), state != "DX" { result.append(("\(band)|S|\(state)", state)) }
            return result
        case .wpxrtty:
            let prefix = wpxPrefix(call)
            return [("P|\(prefix)", L("prefiks {1}", prefix))]
        case .cq160:
            guard fromWVE else { return [country] }
            return area.map { [("S|\($0)", $0)] } ?? []
        case .arrlrtty:
            guard fromWVE else { return [("D|\(CTYTable.dxccKey(other))", other.entity.name)] }
            return area.map { [("S|\($0)", $0)] } ?? []
        case .spdxrtty:
            guard !notScoredInSPDXRTTY.contains(other.entity.prefix) else { return [] }
            var result = [("\(band)|D|\(CTYTable.dxccKey(other))", other.entity.name)]
            if other.entity.prefix == "SP", let area { result.append(("\(band)|W|\(area)", L("powiat {1}", area))) }
            return result
        case .okom:
            guard fromHost, let area else { return [country] }
            return [country, ("\(band)|W|\(area)", L("powiat {1}", area))]
        case .lz:
            if fromHost { return area.map { [("\(band)|W|\($0)", L("okręg {1}", $0))] } ?? [] }
            return Int(exch).map { [("\(band)|Z|\($0)", L("strefa ITU {1}", $0))] } ?? []
        case .sac:
            guard fromHost else { return [] }
            let entity = CTYTable.dxccKey(other), digit = callArea(call)
            return [("\(band)|A|\(entity)\(digit)", "\(entity) \(digit)")]
        case .pacc:
            guard fromHost, dutchProvinces.contains(exch) else { return [] }
            return [("\(band)|\(mode)|W|\(exch)", L("prowincja {1}", exch))]
        case .hadx:
            guard fromHost else { return [country] }
            return area.map { [("\(band)|W|\($0)", L("komitat {1}", $0))] } ?? []
        case .rdxc:
            guard fromHost, let area else { return [country] }
            return [country, ("\(band)|W|\(area)", L("obwód {1}", area))]
        case .cqm:
            if let republic = russianRepublic(call, other) { return [("\(band)|R|\(republic)", L("republika {1}", republic))] }
            let key = other.entity.prefix == "4U1V" ? "4U1V" : CTYTable.dxccKey(other)      // siedziba ONZ w Wiedniu osobno
            return [("\(band)|D|\(key)", other.entity.name)]
        case .pga, .raem:
            return []
        }
    }

    /// Republiki rosyjskie z listy R-150-S (CQ-M): cyfra okręgu i pierwsza litera sufiksu, np. RA4PXX -> 4P (Tatarstan).
    static let russianRepublics: Set<String> = ["1N", "4P", "4S", "4U", "4W", "4Y", "6E", "6I", "6J", "6P", "6Q", "6W", "6X", "6Y",
                                                "9W", "9X", "9Z", "0O", "0Q", "0W", "0Y"]
    static func russianRepublic(_ call: String, _ match: CTYMatch) -> String? {
        guard ["UA", "UA9"].contains(match.entity.prefix) else { return nil }
        let c = Array(call.uppercased())
        guard let i = c.firstIndex(where: { $0.isNumber }), i + 1 < c.count else { return nil }
        let digit = c[i] == "8" ? "9" : c[i] == "7" ? "6" : String(c[i])                     // R8W = 9W, R7X = 6X
        let key = digit + String(c[i + 1])
        return russianRepublics.contains(key) ? key : nil
    }

    /// Współrzędne z wymiany RAEM: „004 53N40O”, „53N40O” (O albo E = wschód). Szerokość N i długość wschodnia dodatnie.
    static func coordinates(_ exchange: String) -> (latitude: Int, longitude: Int)? {
        let text = exchange.uppercased().trimmingCharacters(in: .whitespaces)
        guard let regex = try? NSRegularExpression(pattern: "^(?:[0-9]+ +)?([0-9]{1,2})([NS]) *([0-9]{1,3})([OEW])$"),
              let m = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { return nil }
        let part = (1...4).map { i in Range(m.range(at: i), in: text).map { String(text[$0]) } ?? "" }
        guard let lat = Int(part[0]), let lon = Int(part[2]), lat <= 90, lon <= 180 else { return nil }
        return (part[1] == "S" ? -lat : lat, part[3] == "W" ? -lon : lon)
    }

    /// Moje współrzędne w zapisie RAEM, np. 52N21O.
    static func raemCoordinates(latitude: Double, longitude: Double) -> String {
        let lat = Int(latitude.rounded()), lon = Int(longitude.rounded())
        return "\(abs(lat))\(lat < 0 ? "S" : "N")\(abs(lon))\(lon < 0 ? "W" : "O")"
    }

    /// SP DX RTTY: łączności z UA i EW za 0 punktów, bez mnożnika (prefiksy główne cty.dat).
    static let notScoredInSPDXRTTY: Set<String> = ["UA", "UA2", "UA9", "EU"]
    static let dutchProvinces: Set<String> = ["DR", "FL", "FR", "GD", "GR", "LB", "NB", "NH", "OV", "UT", "ZH", "ZL"]

    /// Skrót obszaru (stan, powiat, okręg): 2-3 litery, bez cyfr.
    static func isArea(_ s: String) -> Bool { (2...3).contains(s.count) && s.allSatisfy { $0.isLetter } }

    /// Okręg stacji skandynawskiej: pierwsza cyfra po prefiksie (SM3ABC, 7S3A, 8S3A -> 3); bez cyfry -> 0.
    static func callArea(_ rawCall: String) -> String {
        let parts = rawCall.uppercased().split(separator: "/").map(String.init)
        guard let first = parts.first else { return "0" }
        if let digit = parts.dropFirst().first(where: { $0.count == 1 && $0.first!.isNumber }) { return digit }   // SM3ABC/7
        let prefixes = parts.dropFirst().filter { !CTYTable.ignoredSuffixes.contains($0) && $0 != "MM" }
        let call = prefixes.first.map { $0.count < first.count ? $0 : first } ?? first                         // OZ/SP5XTF
        return call.dropFirst().first(where: { $0.isNumber }).map(String.init) ?? "0"
    }

    /// Etap TTC (15 min, od pełnego kwadransa).
    static func stage(_ time: Date) -> Int { Int(time.timeIntervalSince1970 / 900) }

    static func dupeKey(kind: ContestKind, call: String, band: String, mode: String, time: Date = Date()) -> String {
        if kind == .ttc { return "\(call.uppercased())|\(band)|S\(stage(time))" }   // raz na pasmo w każdym etapie
        return kind.dupePerMode ? "\(call.uppercased())|\(band)|\(mode)" : "\(call.uppercased())|\(band)"
    }

    /// Wynik sesji (dubel liczony raz; dalsze - bez punktów i mnożników).
    static func score(kind: ContestKind, myCall: String, qsos: [ContestQSOInfo], cty: CTYTable,
                      myExchange: String = "") -> ContestScore {
        var result = ContestScore()
        result.usesMultipliers = kind.usesMultipliers
        var continents = Set<String>()
        if kind == .raem, let here = coordinates(myExchange) { result.polar = abs(here.latitude) > 66 }
        guard let me = cty.lookup(myCall) else { return result }
        let role = role(kind: kind, me: me)
        var seen = Set<String>(), mults = Set<String>()
        var perBand: [String: ContestScore.BandLine] = [:]
        for qso in qsos {
            let key = dupeKey(kind: kind, call: qso.call, band: qso.band, mode: qso.mode, time: qso.time)
            guard !seen.contains(key) else { result.dupes += 1; continue }
            seen.insert(key)
            result.qsos += 1
            var line = perBand[qso.band] ?? .init(band: qso.band)
            line.qsos += 1
            if let other = cty.lookup(qso.call) {
                let p = points(kind: kind, role: role, me: me, other: other, band: qso.band, exchange: qso.exchange,
                               call: qso.call, myExchange: myExchange)
                result.points += p
                line.points += p
                if p > 0 { continents.insert(other.continent) }
                for m in multipliers(kind: kind, role: role, other: other, call: qso.call, band: qso.band, exchange: qso.exchange,
                                     mode: qso.mode)
                where !mults.contains(m.key) {
                    mults.insert(m.key)
                    line.mults += 1
                }
            }
            perBand[qso.band] = line
        }
        result.multipliers = mults.count
        if kind == .spdxrtty { result.factor = min(6, continents.count) }
        result.bands = kind.bands.compactMap { perBand[$0] }
        return result
    }

    /// Ocena łączności w trakcie wpisywania (przed zapisem).
    static func evaluate(kind: ContestKind, myCall: String, call: String, band: String, mode: String, exchange: String,
                         previous: [ContestQSOInfo], cty: CTYTable, time: Date = Date(),
                         myExchange: String = "") -> ContestEvaluation {
        var result = ContestEvaluation()
        let other = cty.lookup(call)
        result.match = other
        let key = dupeKey(kind: kind, call: call, band: band, mode: mode, time: time)
        result.dupe = previous.contains { dupeKey(kind: kind, call: $0.call, band: $0.band, mode: $0.mode, time: $0.time) == key }
        if !band.isEmpty, !kind.bands.contains(band), kind != .generic {
            result.note = L("Pasmo {1} nie jest w tych zawodach punktowane ({2})", band, kind.bands.joined(separator: ", "))
        }
        guard let me = cty.lookup(myCall), let other, !result.dupe else { return result }
        let role = role(kind: kind, me: me)
        result.points = points(kind: kind, role: role, me: me, other: other, band: band, exchange: exchange,
                               call: call, myExchange: myExchange)
        if kind == .arrldx, result.points == 0 {
            result.note = role == .arrlDX ? L("Stacje DX pracują w tych zawodach tylko z W/VE") : L("Stacje W/VE pracują tylko z DX")
        }
        if kind == .spdx, result.points == 0 {
            result.note = role == .spStation ? L("Łączności SP-SP nie są punktowane") : L("Punktowane są tylko łączności ze stacjami SP")
        }
        if [.sac, .pacc].contains(kind), result.points == 0, kind.bands.contains(band) {
            result.note = kind == .sac ? L("Punktowane są tylko łączności ze Skandynawią")
                                       : L("Punktowane są tylko łączności ze stacjami holenderskimi")
        }
        if role == .host, kind != .lz, kind != .rdxc { result.note = L("Punktacja dla stacji z kraju organizatora nie jest wbudowana") }
        var worked = Set<String>()
        for q in previous {
            guard let o = cty.lookup(q.call) else { continue }
            for m in multipliers(kind: kind, role: role, other: o, call: q.call, band: q.band, exchange: q.exchange, mode: q.mode) { worked.insert(m.key) }
        }
        result.newMultipliers = multipliers(kind: kind, role: role, other: other, call: call, band: band, exchange: exchange, mode: mode)
            .filter { !worked.contains($0.key) }.map { $0.label }
        return result
    }
}

/// Eksport Cabrillo 3.0 (format zgłoszeń logów zawodów).
enum Cabrillo {
    static func modeCode(_ qso: QSO) -> String {
        switch qso.mode.uppercased() {
        case "CW": return "CW"
        case "SSB", "AM", "FM": return "PH"
        case "RTTY": return "RY"
        default: return "DG"
        }
    }

    static func export(session: ContestSession, qsos: [QSO], myCall: String, myGrid: String, name: String,
                       claimedScore: Int) -> String {
        let date = DateFormatter(), time = DateFormatter()
        for f in [date, time] { f.timeZone = TimeZone(identifier: "UTC"); f.locale = Locale(identifier: "en_US_POSIX") }
        date.dateFormat = "yyyy-MM-dd"
        time.dateFormat = "HHmm"
        var lines = ["START-OF-LOG: 3.0",
                     "CONTEST: \(session.cabrilloName)",
                     "CALLSIGN: \(myCall.uppercased())",
                     "CATEGORY-OPERATOR: \(session.categoryOperator)",
                     "CATEGORY-ASSISTED: \(session.categoryAssisted)",
                     "CATEGORY-BAND: \(session.categoryBand)",
                     "CATEGORY-MODE: \(session.mode.cabrilloCategory)",
                     "CATEGORY-POWER: \(session.categoryPower)",
                     "CATEGORY-STATION: FIXED",
                     "CATEGORY-TRANSMITTER: \(session.categoryTransmitter)",
                     "CLAIMED-SCORE: \(claimedScore)"]
        if !session.club.isEmpty { lines.append("CLUB: \(session.club)") }
        lines.append("CREATED-BY: QSO Studio \(ADIF.programVersion)")
        if !session.email.isEmpty { lines.append("EMAIL: \(session.email)") }
        if !myGrid.isEmpty { lines.append("GRID-LOCATOR: \(myGrid.uppercased())") }
        if !name.isEmpty { lines.append("NAME: \(name)") }
        for line in session.address.split(separator: "\n") where !line.isEmpty { lines.append("ADDRESS: \(line)") }
        lines.append("OPERATORS: \(session.operators.isEmpty ? myCall.uppercased() : session.operators.uppercased())")
        for line in session.soapbox.split(separator: "\n") where !line.isEmpty { lines.append("SOAPBOX: \(line)") }
        if session.kind == .pga { lines.append("CATEGORY: \(pgaCategory(session, myCall: myCall))") }
        for q in qsos.sorted(by: { $0.start < $1.start }) {
            let khz = String(q.freqHz / 1000)
            var sent = q.extra["STX_STRING"] ?? q.extra["STX"].map { String(format: "%03d", Int($0) ?? 0) } ?? ""
            var rcvd = q.extra["SRX_STRING"] ?? q.extra["SRX"].map { String(format: "%03d", Int($0) ?? 0) } ?? ""
            if session.kind == .cqwwrtty { sent = zoneAndArea(sent); rcvd = zoneAndArea(rcvd) }
            // CWT / SST / MST: wymiana bez RST (imię + numer / stan), jak w N1MM
            let fields = session.kind.hasRST
                ? [pad(khz, 5), modeCode(q), date.string(from: q.start), time.string(from: q.start),
                   pad(myCall.uppercased(), 13), pad(q.rstSent, 3), pad(sent, 6),
                   pad(q.call.uppercased(), 13), pad(q.rstRcvd, 3), pad(rcvd, 6)]
                : [pad(khz, 5), modeCode(q), date.string(from: q.start), time.string(from: q.start),
                   pad(myCall.uppercased(), 13), pad(sent, 14),
                   pad(q.call.uppercased(), 13), pad(rcvd, 14)]
            lines.append(ADIF.ascii("QSO: " + fields.joined(separator: " ")).trimmingCharacters(in: .whitespaces))
        }
        lines.append("END-OF-LOG:")
        return lines.joined(separator: "\r\n") + "\r\n"
    }

    /// CQ WW RTTY: strefa i stan / prowincja; stacje spoza USA i Kanady mają w tym polu „DX” (cqwwrtty.com/cabrillo.htm).
    static func zoneAndArea(_ exchange: String) -> String {
        let parts = exchange.split(separator: " ").map(String.init)
        guard let first = parts.first else { return "" }
        return (Int(first).map { String(format: "%02d", $0) } ?? first) + " " + (parts.count > 1 ? parts[1] : "DX")
    }

    /// Kategoria PGA-TEST (regulamin, pkt 10): SO / MO, stacje spoza SP - OPEN; QRP tylko indywidualnie.
    static func pgaCategory(_ session: ContestSession, myCall: String) -> String {
        let mode = session.mode == .mixed ? "MIX" : session.mode.rawValue
        let call = myCall.uppercased()
        guard ["SP", "SQ", "SN", "SO", "SR", "3Z", "HF"].contains(where: { call.hasPrefix($0) }) else { return "OPEN-\(mode)" }
        if session.categoryOperator == "MULTI-OP" { return "MO-\(mode)" }
        return session.categoryPower == "QRP" ? "SO-QRP-\(mode)" : "SO-\(mode)"
    }

    private static func pad(_ s: String, _ width: Int) -> String {
        s.count >= width ? s : s + String(repeating: " ", count: width - s.count)
    }
}
