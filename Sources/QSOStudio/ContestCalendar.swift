import Foundation

/// Kalendarz zawodów: terminy liczone w programie z reguł regulaminów („ostatni pełny weekend października”), więc działa
/// bez internetu i na kolejne lata. Reguły sprawdzone z terminami opublikowanymi na lata 2026 i 2027 (Tests/Linux/contest).
/// Pojedyncze terminy (bez stałej reguły) mają rok i znikają z kalendarza po zawodach.
enum ContestCalendar {
    enum Category: String, CaseIterable, Identifiable {
        case international, polish, weekly
        var id: String { rawValue }
        var name: String {
            switch self {
            case .international: return L("Międzynarodowe")
            case .polish: return L("Krajowe (SP)")
            case .weekly: return L("Cotygodniowe mini-zawody CW")
            }
        }
    }

    /// Reguła terminu. Godziny są w UTC.
    enum Rule {
        /// Weekend miesiąca wg soboty: 1...4 - kolejna sobota, -1 - ostatni pełny weekend, -2 - przedostatni pełny weekend.
        /// `start` - minuty od soboty 00:00 (ujemne: piątek); `notBefore` - najwcześniejszy dzień miesiąca.
        case weekend(month: Int, nth: Int, start: Int, notBefore: Int = 1)
        /// Ostatni taki dzień miesiąca (1 = niedziela … 7 = sobota).
        case lastWeekday(month: Int, weekday: Int, start: Int)
        /// Co roku tego samego dnia.
        case yearly(month: Int, day: Int, start: Int)
        /// Jeden termin.
        case once(year: Int, month: Int, day: Int, start: Int)
        /// Co miesiąc: n-ty dzień tygodnia; początek zimą (listopad-marzec) i latem (kwiecień-październik).
        case monthly(nth: Int, weekday: Int, winter: Int, summer: Int)
        /// Co tydzień.
        case weekly(weekday: Int, start: Int)
    }

    struct Entry: Identifiable {
        let id: String
        let name: String
        let modes: [String]                 // CW, SSB, RTTY, FT8…
        var category: Category = .international
        let rule: Rule
        let minutes: Int
        /// Zawody z punktacją w programie i emisje do wyboru przy rozpoczęciu logu.
        var kind: ContestKind?
        var startModes: [ContestMode] = []
        var url: String?
        /// Regulamin na ten rok nie był jeszcze ogłoszony - termin z poprzedniej edycji.
        var tentative = false

        var rulesURL: URL? { url.flatMap { URL(string: $0) } ?? kind?.rulesURL }
    }

    struct Event: Identifiable {
        let entry: Entry
        let start: Date
        let end: Date
        var id: String { "\(entry.id)-\(Int(start.timeIntervalSince1970))" }
        func isRunning(_ now: Date) -> Bool { start <= now && now < end }
    }

    static let utc: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }()

    private static let day = 1440

    // MARK: - Lista zawodów

    static let entries: [Entry] = {
        let h = 60
        var list: [Entry] = []
        func add(_ id: String, _ name: String, _ modes: [String], _ rule: Rule, _ minutes: Int,
                 kind: ContestKind? = nil, start: [ContestMode] = [], url: String? = nil,
                 category: Category = .international, tentative: Bool = false) {
            list.append(Entry(id: id, name: name, modes: modes, category: category, rule: rule, minutes: minutes,
                              kind: kind, startModes: start, url: url, tentative: tentative))
        }
        // z punktacją w programie
        add("arrl-rtty", "ARRL RTTY Roundup", ["RTTY"], .weekend(month: 1, nth: 1, start: 18 * h, notBefore: 2), 30 * h,
            kind: .arrlrtty, start: [.rtty])
        add("ha-dx", "HA DX Contest", ["CW", "SSB"], .weekend(month: 1, nth: 3, start: 12 * h), 24 * h,
            kind: .hadx, start: [.cw, .ssb, .mixed])
        add("cq160-cw", "CQ WW 160 m CW", ["CW"], .weekend(month: 1, nth: -1, start: -2 * h), 48 * h, kind: .cq160, start: [.cw])
        add("cq160-ssb", "CQ WW 160 m SSB", ["SSB"], .lastWeekday(month: 2, weekday: 6, start: 22 * h), 48 * h, kind: .cq160, start: [.ssb])
        add("wpx-rtty", "CQ WPX RTTY", ["RTTY"], .weekend(month: 2, nth: 2, start: 0), 48 * h, kind: .wpxrtty, start: [.rtty])
        add("pacc", "PACC", ["CW", "SSB"], .weekend(month: 2, nth: 2, start: 12 * h), 24 * h, kind: .pacc, start: [.cw, .ssb, .mixed])
        add("arrl-dx-cw", "ARRL International DX CW", ["CW"], .weekend(month: 2, nth: 3, start: 0), 48 * h, kind: .arrldx, start: [.cw])
        add("arrl-dx-ssb", "ARRL International DX SSB", ["SSB"], .weekend(month: 3, nth: 1, start: 0), 48 * h, kind: .arrldx, start: [.ssb])
        add("wpx-ssb", "CQ WPX SSB", ["SSB"], .weekend(month: 3, nth: -1, start: 0), 48 * h, kind: .cqwpx, start: [.ssb])
        add("sp-dx", "SP DX Contest", ["CW", "SSB"], .weekend(month: 4, nth: 1, start: 15 * h), 24 * h, kind: .spdx, start: [.cw, .ssb, .mixed])
        add("okom-ssb", "OK/OM DX Contest SSB", ["SSB"], .weekend(month: 4, nth: 2, start: 12 * h), 24 * h, kind: .okom, start: [.ssb],
            url: "https://okomdx.crk.cz/index.php?page=SSB-rules-english")
        add("spdx-rtty", "SP DX RTTY Contest", ["RTTY"], .weekend(month: 4, nth: 4, start: 12 * h), 24 * h, kind: .spdxrtty, start: [.rtty])
        add("wpx-cw", "CQ WPX CW", ["CW"], .weekend(month: 5, nth: -1, start: 0), 48 * h, kind: .cqwpx, start: [.cw])
        add("iaru", "IARU HF World Championship", ["CW", "SSB"], .weekend(month: 7, nth: 2, start: 12 * h), 24 * h,
            kind: .iaru, start: [.cw, .ssb, .mixed])
        add("sac-cw", "Scandinavian Activity Contest CW", ["CW"], .weekend(month: 9, nth: 3, start: 12 * h), 24 * h, kind: .sac, start: [.cw])
        add("cqww-rtty", "CQ WW RTTY", ["RTTY"], .weekend(month: 9, nth: -1, start: 0), 48 * h, kind: .cqwwrtty, start: [.rtty])
        add("sac-ssb", "Scandinavian Activity Contest SSB", ["SSB"], .weekend(month: 10, nth: 2, start: 12 * h), 24 * h, kind: .sac, start: [.ssb])
        add("cqww-ssb", "CQ WW DX SSB", ["SSB"], .weekend(month: 10, nth: -1, start: 0), 48 * h, kind: .cqww, start: [.ssb])
        add("okom-cw", "OK/OM DX Contest CW", ["CW"], .weekend(month: 11, nth: 2, start: 12 * h), 24 * h, kind: .okom, start: [.cw])
        add("lz-dx", "LZ DX Contest", ["CW", "SSB"], .weekend(month: 11, nth: 3, start: 12 * h), 24 * h, kind: .lz, start: [.cw, .ssb, .mixed])
        add("cqww-cw", "CQ WW DX CW", ["CW"], .weekend(month: 11, nth: -1, start: 0), 48 * h, kind: .cqww, start: [.cw])
        add("rdxc", "Russian DX Contest", ["CW", "SSB"], .weekend(month: 3, nth: 3, start: 12 * h), 24 * h, kind: .rdxc, start: [.cw, .ssb, .mixed])
        add("cq-m", "CQ-M International DX", ["CW", "SSB"], .weekend(month: 5, nth: 2, start: 12 * h), 24 * h, kind: .cqm, start: [.cw, .ssb, .mixed])
        add("raem", "RAEM Contest", ["CW"], .weekend(month: 12, nth: 4, start: 24 * h), 12 * h, kind: .raem, start: [.cw])   // niedziela
        // sam termin (bez punktacji w programie)
        add("uba-ssb", "UBA DX Contest SSB", ["SSB"], .lastWeekday(month: 1, weekday: 7, start: 13 * h), 24 * h,
            url: "https://uba.be/en/hf/contest-rules/uba-dx-contest")
        add("ref-cw", "REF Contest CW", ["CW"], .lastWeekday(month: 1, weekday: 7, start: 6 * h), 36 * h, url: "https://concours.r-e-f.org/contest/")
        add("uba-cw", "UBA DX Contest CW", ["CW"], .lastWeekday(month: 2, weekday: 7, start: 13 * h), 24 * h,
            url: "https://uba.be/en/hf/contest-rules/uba-dx-contest")
        add("ref-ssb", "REF Contest SSB", ["SSB"], .lastWeekday(month: 2, weekday: 7, start: 6 * h), 36 * h, url: "https://concours.r-e-f.org/contest/")
        add("bartg", "BARTG HF RTTY", ["RTTY"], .weekend(month: 3, nth: 3, start: 2 * h), 48 * h, url: "https://bartg.org.uk/bartg-hf-rtty-contest/")
        add("ea-rtty", "EA RTTY Contest", ["RTTY"], .weekend(month: 4, nth: 1, start: 12 * h), 24 * h, url: "https://concursos.ure.es/en/eartty")
        add("jidx-cw", "Japan International DX CW", ["CW"], .weekend(month: 4, nth: 2, start: 7 * h), 30 * h)
        add("helvetia", "Helvetia Contest", ["CW", "SSB"], .weekend(month: 4, nth: -1, start: 13 * h), 24 * h)
        add("ari", "ARI International DX", ["CW", "SSB", "RTTY"], .weekend(month: 5, nth: 1, start: 12 * h), 24 * h)
        add("volta", "Alessandro Volta RTTY", ["RTTY"], .weekend(month: 5, nth: 2, start: 12 * h), 24 * h)
        add("smre-cw", "King of Spain CW", ["CW"], .weekend(month: 5, nth: 3, start: 12 * h), 24 * h, url: "https://concursos.ure.es/en/")
        add("arrl-digi", "ARRL International Digital", ["FT8", "FT4"], .weekend(month: 6, nth: 1, start: 18 * h), 30 * h,
            url: "https://www.arrl.org/arrl-digital-contest")
        add("aa-cw", "All Asian DX CW", ["CW"], .weekend(month: 6, nth: 3, start: 0), 48 * h)
        add("smre-ssb", "King of Spain SSB", ["SSB"], .weekend(month: 6, nth: 4, start: 12 * h), 24 * h, url: "https://concursos.ure.es/en/")
        add("iota", "RSGB IOTA Contest", ["CW", "SSB"], .weekend(month: 7, nth: -1, start: 12 * h), 24 * h, url: "https://www.rsgbcc.org/hf/")
        add("euhfc", "European HF Championship", ["CW", "SSB"], .weekend(month: 8, nth: 1, start: 12 * h), 12 * h)
        add("wae-cw", "Worked All Europe CW", ["CW"], .weekend(month: 8, nth: 2, start: 0), 48 * h,
            url: "https://www.darc.de/der-club/referate/conteste/wae-dx-contest/en/wae-rules/")
        add("sartg", "SARTG WW RTTY", ["RTTY"], .weekend(month: 8, nth: 3, start: 0), 40 * h)
        add("yo-dx", "YO DX HF Contest", ["CW", "SSB"], .weekend(month: 8, nth: -2, start: 12 * h), 24 * h)
        add("ww-digi", "World Wide Digi DX", ["FT8", "FT4"], .weekend(month: 8, nth: -1, start: 12 * h), 24 * h)
        add("aa-ssb", "All Asian DX SSB", ["SSB"], .weekend(month: 9, nth: 1, start: 0), 48 * h)
        add("wae-ssb", "Worked All Europe SSB", ["SSB"], .weekend(month: 9, nth: 2, start: 0), 48 * h,
            url: "https://www.darc.de/der-club/referate/conteste/wae-dx-contest/en/wae-rules/")
        add("yu-dx", "YU DX Contest", ["CW", "SSB"], .weekend(month: 9, nth: -1, start: 12 * h), 24 * h)
        add("oc-ssb", "Oceania DX SSB", ["SSB"], .weekend(month: 10, nth: 1, start: 6 * h), 24 * h)
        add("oc-cw", "Oceania DX CW", ["CW"], .weekend(month: 10, nth: 2, start: 6 * h), 24 * h)
        add("wag", "Worked All Germany", ["CW", "SSB"], .weekend(month: 10, nth: 3, start: 15 * h), 24 * h)
        add("wae-rtty", "Worked All Europe RTTY", ["RTTY"], .weekend(month: 11, nth: 2, start: 0), 48 * h,
            url: "https://www.darc.de/der-club/referate/conteste/wae-dx-contest/en/wae-rules/")
        add("jidx-ssb", "Japan International DX SSB", ["SSB"], .weekend(month: 11, nth: 2, start: 7 * h), 30 * h)
        add("arrl-160", "ARRL 160 m", ["CW"], .weekend(month: 12, nth: 1, start: -2 * h), 42 * h, url: "https://www.arrl.org/160-meter")
        add("ft-challenge", "FT Challenge", ["FT8", "FT4"], .weekend(month: 12, nth: 1, start: 18 * h), 30 * h)
        add("arrl-10", "ARRL 10 m", ["CW", "SSB"], .weekend(month: 12, nth: 2, start: 0), 48 * h, url: "https://www.arrl.org/10-meter")
        add("okdx-rtty", "OK DX RTTY", ["RTTY"], .weekend(month: 12, nth: 3, start: 0), 24 * h)
        add("9a-dx", "9A DX Contest", ["CW", "SSB"], .weekend(month: 12, nth: 3, start: 14 * h), 24 * h)
        add("darc-xmas", "DARC Christmas Contest", ["CW", "SSB"], .yearly(month: 12, day: 26, start: 8 * h + 30), 150)
        // krajowe: PGA-TEST wg regulaminu 2026; pojedyncze terminy wg kalendarza sp9cxn.pzk.pl
        add("pga", "PGA-TEST", ["CW", "SSB"], .monthly(nth: 2, weekday: 7, winter: 7 * h, summer: 6 * h), h,
            kind: .pga, start: [.cw, .ssb, .mixed], category: .polish)
        let sp9cxn = "https://sp9cxn.pzk.pl/kalendarz.html"
        func once(_ id: String, _ name: String, _ modes: [String], _ y: Int, _ m: Int, _ d: Int, _ hour: Int, _ minutes: Int,
                  tentative: Bool = false) {
            add(id, name, modes, .once(year: y, month: m, day: d, start: hour * h), minutes, url: sp9cxn, category: .polish, tentative: tentative)
        }
        once("hold-wlkp", "Hołd Powstańcom Wielkopolskim", [], 2026, 12, 27, 16, 120)
        once("omp-ft-12", "OMP ARKI FT8/FT4, tura XII", ["FT8", "FT4"], 2026, 12, 30, 16, 120, tentative: true)
        once("omp-digi-1", "OMP ARKI DIGI, tura I", ["DIGI"], 2027, 1, 7, 16, 120, tentative: true)
        once("omp-hf-1", "OMP ARKI HF, tura I", ["CW", "SSB"], 2027, 1, 14, 16, 120, tentative: true)
        once("sp-otc", "SP OTC", [], 2027, 1, 17, 6, 60)
        once("robinson", "Robinsonowie Warszawscy", ["CW", "SSB"], 2027, 1, 17, 16, 120, tentative: true)
        once("powst-stycz", "Powstanie Styczniowe 1863", ["CW", "SSB"], 2027, 1, 22, 16, 120, tentative: true)
        once("pga-digi-1", "PGA-DIGI", ["DIGI"], 2027, 1, 23, 7, 60, tentative: true)
        once("omp-ft-1", "OMP ARKI FT8/FT4, tura I", ["FT8", "FT4"], 2027, 1, 28, 16, 120, tentative: true)
        once("omp-digi-2", "OMP ARKI DIGI, tura II", ["DIGI"], 2027, 2, 4, 16, 120, tentative: true)
        once("hufiec-zhp", "Zawody o Puchar Komendanta Hufca ZHP", [], 2027, 2, 7, 6, 60)
        once("podkarpackie", "Zawody Podkarpackie", [], 2027, 2, 7, 7, 60)
        once("zaslubiny", "Zaślubiny Polski z Morzem", [], 2027, 2, 7, 16, 120)
        once("omp-hf-2", "OMP ARKI HF, tura II", ["CW", "SSB"], 2027, 2, 11, 16, 120, tentative: true)
        once("walka", "Walka i Nadzieja", ["CW", "SSB"], 2027, 2, 14, 16, 120, tentative: true)
        once("gwiazdy", "Sięgaj do Gwiazd", [], 2027, 2, 20, 7, 120)
        once("mysl-brat", "Dzień Myśli Braterskiej", [], 2027, 2, 22, 16, 120)
        once("omp-ft-2", "OMP ARKI FT8/FT4, tura II", ["FT8", "FT4"], 2027, 2, 25, 16, 120, tentative: true)
        once("pga-digi-2", "PGA-DIGI", ["DIGI"], 2027, 2, 27, 7, 60, tentative: true)
        once("zapomniani", "Zapomniani Bohaterowie", ["CW", "SSB"], 2027, 3, 2, 16, 120, tentative: true)
        once("omp-digi-3", "OMP ARKI DIGI, tura III", ["DIGI"], 2027, 3, 4, 16, 120, tentative: true)
        once("jaroslaw", "Zawody o Puchar Burmistrza Jarosławia", [], 2027, 3, 7, 6, 60)
        once("omp-hf-3", "OMP ARKI HF, tura III", ["CW", "SSB"], 2027, 3, 11, 16, 120, tentative: true)
        once("syrenka", "O Statuetkę Syrenki Warszawskiej", [], 2027, 3, 13, 16, 90)
        once("wiosna", "Pierwszy Dzień Wiosny", [], 2027, 3, 21, 17, 60)
        once("omp-ft-3", "OMP ARKI FT8/FT4, tura III", ["FT8", "FT4"], 2027, 3, 25, 15, 120, tentative: true)
        once("pisanka", "Zawody o Pisankę Wielkanocną HF", [], 2027, 3, 26, 17, 60)
        once("pga-digi-3", "PGA-DIGI", ["DIGI"], 2027, 3, 27, 7, 60, tentative: true)
        // mini-zawody
        func weekly(_ kind: ContestKind, _ slots: [(weekday: Int, start: Int)]) {
            for (i, slot) in slots.enumerated() {
                add("\(kind.rawValue)-\(i)", kind.name, ["CW"], .weekly(weekday: slot.weekday, start: slot.start), h,
                    kind: kind, start: [.cw], category: .weekly)
            }
        }
        weekly(.cwt, [(4, 13 * h), (4, 19 * h), (5, 3 * h), (5, 7 * h)])
        weekly(.sst, [(6, 20 * h), (2, 0)])
        weekly(.mst, [(2, 13 * h), (2, 19 * h), (3, 3 * h)])
        weekly(.ttc, [(3, 19 * h + 30)])
        return list
    }()

    // MARK: - Terminy

    private static func date(_ y: Int, _ m: Int, _ d: Int, _ minutes: Int) -> Date? {
        utc.date(from: DateComponents(year: y, month: m, day: d)).map { $0.addingTimeInterval(Double(minutes) * 60) }
    }

    /// Dni miesiąca przypadające w dany dzień tygodnia (1 = niedziela … 7 = sobota).
    private static func days(_ year: Int, _ month: Int, weekday: Int) -> (days: [Int], count: Int) {
        guard let first = date(year, month, 1, 0), let count = utc.range(of: .day, in: .month, for: first)?.count else { return ([], 0) }
        let shift = (weekday - utc.component(.weekday, from: first) + 7) % 7
        return (Array(stride(from: 1 + shift, through: count, by: 7)), count)
    }

    /// Początki zawodów w danym roku.
    static func starts(_ rule: Rule, year: Int) -> [Date] {
        switch rule {
        case let .weekend(month, nth, start, notBefore):
            let (all, count) = days(year, month, weekday: 7)
            let index: Int
            let saturdays: [Int]
            if nth > 0 {
                saturdays = all.filter { $0 >= notBefore }
                index = nth - 1
            } else {
                saturdays = all.filter { $0 < count }                      // pełny weekend: niedziela w tym samym miesiącu
                index = saturdays.count + nth
            }
            guard saturdays.indices.contains(index) else { return [] }
            return [date(year, month, saturdays[index], start)].compactMap { $0 }
        case let .lastWeekday(month, weekday, start):
            return [days(year, month, weekday: weekday).days.last.flatMap { date(year, month, $0, start) }].compactMap { $0 }
        case let .yearly(month, day, start):
            return [date(year, month, day, start)].compactMap { $0 }
        case let .once(y, month, day, start):
            return y == year ? [date(y, month, day, start)].compactMap { $0 } : []
        case let .monthly(nth, weekday, winter, summer):
            return (1...12).compactMap { month in
                let list = days(year, month, weekday: weekday).days
                guard list.indices.contains(nth - 1) else { return nil }
                return date(year, month, list[nth - 1], (4...10).contains(month) ? summer : winter)
            }
        case let .weekly(weekday, start):
            return (1...12).flatMap { month in days(year, month, weekday: weekday).days.compactMap { date(year, month, $0, start) } }
        }
    }

    /// Zawody trwające albo zaczynające się w przedziale, wg czasu rozpoczęcia.
    static func events(from: Date, to: Date, entries: [Entry] = ContestCalendar.entries) -> [Event] {
        let years = (utc.component(.year, from: from) - 1)...(utc.component(.year, from: to) + 1)
        var result: [Event] = []
        for entry in entries {
            for year in years {
                for start in starts(entry.rule, year: year) where start < to {
                    let end = start.addingTimeInterval(Double(entry.minutes) * 60)
                    if end > from { result.append(Event(entry: entry, start: start, end: end)) }
                }
            }
        }
        return result.sorted { ($0.start, $0.entry.name) < ($1.start, $1.entry.name) }
    }

    // MARK: - Eksport do Kalendarza (iCalendar, RFC 5545)

    /// Plik .ics z przypomnieniem przed zawodami (`reminder` - minuty, 0 = bez).
    static func ics(_ events: [Event], reminder: Int = 60, now: Date = Date()) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "yyyyMMdd'T'HHmmss'Z'"
        var lines = ["BEGIN:VCALENDAR", "VERSION:2.0", "PRODID:-//QSO Studio//Contest Calendar//PL", "CALSCALE:GREGORIAN"]
        for e in events {
            lines += ["BEGIN:VEVENT", "UID:\(e.id)@qsostudio", "DTSTAMP:\(f.string(from: now))",
                      "DTSTART:\(f.string(from: e.start))", "DTEND:\(f.string(from: e.end))",
                      "SUMMARY:\(escape(title(e.entry)))"]
            if let url = e.entry.rulesURL { lines.append("URL:\(url.absoluteString)") }
            if let kind = e.entry.kind { lines.append("DESCRIPTION:\(escape(kind.summary))") }
            if reminder > 0 {
                lines += ["BEGIN:VALARM", "ACTION:DISPLAY", "DESCRIPTION:\(escape(title(e.entry)))", "TRIGGER:-PT\(reminder)M", "END:VALARM"]
            }
            lines.append("END:VEVENT")
        }
        lines.append("END:VCALENDAR")
        return lines.map(fold).joined(separator: "\r\n") + "\r\n"
    }

    static func title(_ entry: Entry) -> String {
        entry.modes.isEmpty || entry.modes.contains(where: { entry.name.contains($0) }) ? entry.name
            : "\(entry.name) (\(entry.modes.joined(separator: "/")))"
    }

    private static func escape(_ s: String) -> String {
        s.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: ";", with: "\\;")
            .replacingOccurrences(of: ",", with: "\\,").replacingOccurrences(of: "\n", with: "\\n")
    }

    /// Wiersz najwyżej 75 bajtów, dalszy ciąg od spacji.
    private static func fold(_ line: String) -> String {
        var out = "", width = 0
        for ch in line {
            let n = String(ch).utf8.count
            if width + n > 73 { out += "\r\n "; width = 1 }
            out.append(ch)
            width += n
        }
        return out
    }
}
