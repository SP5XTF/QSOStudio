import SwiftUI
import AppKit
import Combine
import UniformTypeIdentifiers

/// Zakładka ZAWODY → Kalendarz: nadchodzące zawody z odliczaniem, regulaminem i rozpoczęciem logu.
struct ContestCalendarView: View, Equatable {
    /// Rozpoczęcie logu zawodów (pytanie o potwierdzenie pokazuje ContestView).
    let onStart: (ContestKind, ContestMode) -> Void
    /// ContestView odświeża się przy każdym odczycie z radia - lista terminów nie musi (wzór: EmbeddedLogbook).
    nonisolated static func == (lhs: ContestCalendarView, rhs: ContestCalendarView) -> Bool { true }

    @AppStorage("contest.calendar.days") private var days = 60
    @AppStorage("contest.calendar.mode") private var modeFilter = ""
    @AppStorage("contest.calendar.polish") private var showPolish = true
    @AppStorage("contest.calendar.weekly") private var showWeekly = false
    @AppStorage("contest.calendar.scored") private var scoredOnly = false
    @State private var now = Date()
    @State private var message: String?
    private let clock = Timer.publish(every: 30, on: .main, in: .common).autoconnect()

    private var events: [ContestCalendar.Event] {
        let entries = ContestCalendar.entries.filter { e in
            (showPolish || e.category != .polish) && (showWeekly || e.category != .weekly) && (!scoredOnly || e.kind != nil) && matches(e)
        }
        return ContestCalendar.events(from: now, to: now.addingTimeInterval(Double(days) * 86_400), entries: entries)
    }

    private func matches(_ e: ContestCalendar.Entry) -> Bool {
        switch modeFilter {
        case "": return true
        case "DIGI": return e.modes.isEmpty || !Set(e.modes).isDisjoint(with: ["RTTY", "FT8", "FT4", "DIGI"])
        default: return e.modes.isEmpty || e.modes.contains(modeFilter)     // bez podanej emisji - zawsze widoczne
        }
    }

    var body: some View {
        let list = events
        VStack(alignment: .leading, spacing: 8) {
            filters(list)
            if let message { Text(message).font(.caption).foregroundStyle(.secondary) }
            if list.isEmpty {
                Text(L("Brak zawodów w tym okresie - zmień filtry albo wydłuż okres.")).foregroundStyle(.secondary)
                Spacer(minLength: 0)
            } else {
                ScrollView(.vertical) {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(list) { event in
                            row(event)
                            Divider()
                        }
                    }
                }
            }
            HStack(spacing: 6) {
                Text(L("Terminy są liczone z reguł regulaminów. Przed zawodami sprawdź regulamin - organizator może zmienić termin."))
                    .fixedSize(horizontal: false, vertical: true)
                Link("WA7BNM Contest Calendar", destination: URL(string: "https://www.contestcalendar.com")!)
                Link(L("Kalendarz SP9CXN"), destination: URL(string: "https://sp9cxn.pzk.pl/kalendarz.html")!)
            }
            .font(.caption).foregroundStyle(.secondary)
        }
        .onReceive(clock) { now = $0 }
    }

    private func filters(_ list: [ContestCalendar.Event]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                Picker(L("Okres"), selection: $days) {
                    Text(L("{1} dni", 14)).tag(14)
                    Text(L("{1} dni", 60)).tag(60)
                    Text(L("{1} dni", 180)).tag(180)
                    Text(L("rok")).tag(365)
                }
                .fixedSize()
                Picker(L("Emisja"), selection: $modeFilter) {
                    Text(L("wszystkie")).tag("")
                    Text("CW").tag("CW")
                    Text("SSB").tag("SSB")
                    Text("RTTY / FT8").tag("DIGI")
                }
                .fixedSize()
                Button(L("Eksport do Kalendarza…")) { export(list) }
                    .disabled(list.isEmpty)
                    .help(L("Zapisuje widoczne zawody do pliku .ics z przypomnieniem godzinę wcześniej - otwórz go w Kalendarzu macOS"))
            }
            HStack(spacing: 14) {
                Toggle(L("Krajowe (SP)"), isOn: $showPolish)
                Toggle(L("Cotygodniowe mini-zawody CW"), isOn: $showWeekly)
                Toggle(L("Tylko z punktacją w programie"), isOn: $scoredOnly)
            }
            .font(.callout)
        }
        .controlSize(.small)
    }

    private func row(_ event: ContestCalendar.Event) -> some View {
        let running = event.isRunning(now)
        return HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 1) {
                Text(Self.range(event, timeZone: TimeZone(identifier: "UTC")!) + " UTC")
                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                Text(L("lokalnie: {1}", Self.range(event, timeZone: .current)))
                    .font(.system(size: 10, design: .monospaced)).foregroundStyle(.secondary)
            }
            .frame(width: 250, alignment: .leading)
            VStack(alignment: .leading, spacing: 1) {
                Text(event.entry.name).bold()
                HStack(spacing: 6) {
                    if !event.entry.modes.isEmpty { Text(event.entry.modes.joined(separator: " / ")) }
                    Text(running ? L("TRWA - koniec za {1}", Self.countdown(event.end.timeIntervalSince(now)))
                                 : L("za {1}", Self.countdown(event.start.timeIntervalSince(now))))
                        .foregroundStyle(running ? Theme.ok : Color.secondary)
                    if event.entry.tentative {
                        Text(L("termin wstępny")).foregroundStyle(Theme.warn)
                            .help(L("Regulamin tej edycji nie był jeszcze ogłoszony, gdy termin trafił do programu"))
                    }
                }
                .font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            if let url = event.entry.rulesURL { Link(L("Regulamin"), destination: url).font(.caption) }
            startButton(event.entry)
        }
        .padding(.vertical, 5)
        .background(running ? Theme.ok.opacity(0.10) : Color.clear)
    }

    @ViewBuilder private func startButton(_ entry: ContestCalendar.Entry) -> some View {
        if let kind = entry.kind, let first = entry.startModes.first {
            if entry.startModes.count == 1 {
                Button(L("Rozpocznij log…")) { onStart(kind, first) }.controlSize(.small)
            } else {
                Menu(L("Rozpocznij log…")) {
                    ForEach(entry.startModes) { mode in Button(mode.rawValue) { onStart(kind, mode) } }
                }
                .controlSize(.small).fixedSize()
            }
        } else {
            Text(L("bez punktacji")).font(.caption).foregroundStyle(.secondary)
                .help(L("Program nie liczy punktów tych zawodów - w kalendarzu jest sam termin"))
        }
    }

    /// „sob. 03.04 15:00 - niedz. 04.04 14:59”: koniec o pełnej godzinie jako ostatnia minuta (jak w regulaminach).
    private static func range(_ event: ContestCalendar.Event, timeZone: TimeZone) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: AppLanguage.current == .en ? "en_GB" : "pl_PL")
        f.timeZone = timeZone
        f.dateFormat = "EE dd.MM HH:mm"
        let last = event.end.addingTimeInterval(-60)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let start = f.string(from: event.start)
        if calendar.isDate(event.start, inSameDayAs: last) { f.dateFormat = "HH:mm" }
        return start + " - " + f.string(from: last)
    }

    private static func countdown(_ seconds: TimeInterval) -> String {
        let minutes = max(0, Int(seconds / 60))
        if minutes >= 2880 { return L("{1} dni", minutes / 1440) }
        return minutes >= 60 ? L("{1} godz. {2} min", minutes / 60, minutes % 60) : L("{1} min", minutes)
    }

    private func export(_ list: [ContestCalendar.Event]) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [UTType(filenameExtension: "ics") ?? .plainText]
        panel.nameFieldStringValue = "QSO-Studio-zawody.ics"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try ContestCalendar.ics(list).write(to: url, atomically: true, encoding: .utf8)
            message = L("Zapisano {1} zawodów: {2}. Otwórz plik, żeby dodać je do Kalendarza.", list.count, url.lastPathComponent)
        } catch {
            message = L("Zapis kalendarza nie powiódł się: {1}", error.localizedDescription)
        }
    }
}
