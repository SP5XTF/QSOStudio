import SwiftUI
import AppKit

// MARK: - Osobne logi (Generic logbooks)

/// Osobny log: np. wtorkowe łączności RGR, aktywacja, próby - osobny plik, bez wysyłki do QRZ, LoTW, eQSL, Club Log
/// i innych serwisów. Łączności z formularza okna głównego (także FT8, CW, zawody, WSJT-X) trafiają tu zamiast do
/// głównego dziennika, gdy log jest aktywny. Dane stacji (imię, QTH, lokator) formularz pobiera z QRZ / HamQTH jak
/// zawsze - i można je poprawić przed zapisem albo potem w edycji. Eksport do pliku ADIF.
struct SideLog: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
    var created = Date()
    /// Dopisywane do uwag każdej łączności zapisanej w tym logu (np. „Sesja nr 12”); puste - nic.
    var note = ""
    var qsos: [QSO] = []                                    // najnowsze pierwsze
}

@MainActor
final class SideLogStore: ObservableObject {
    static let shared = SideLogStore()

    @Published private(set) var logs: [SideLog] = []
    /// Log, do którego idą nowe łączności (nil - główny dziennik).
    @Published var activeID: UUID? {
        didSet { UserDefaults.standard.set(activeID?.uuidString, forKey: "sideLogs.active") }
    }

    var active: SideLog? { activeID.flatMap { id in logs.first { $0.id == id } } }

    private let folder: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("QSO Studio/Osobne logi", isDirectory: true)
    }()

    private init() {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        logs = files.filter { $0.pathExtension == "json" }
            .compactMap { try? decoder.decode(SideLog.self, from: Data(contentsOf: $0)) }
            .sorted { $0.created > $1.created }
        activeID = UserDefaults.standard.string(forKey: "sideLogs.active").flatMap(UUID.init(uuidString:))
        if let id = activeID, !logs.contains(where: { $0.id == id }) { activeID = nil }
    }

    // MARK: Logi

    @discardableResult
    func create(name: String) -> SideLog {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        let log = SideLog(name: trimmed.isEmpty ? Self.defaultName() : trimmed)
        logs.insert(log, at: 0)
        save(log)
        return log
    }

    static func defaultName() -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return L("Log {1}", f.string(from: Date()))
    }

    func rename(_ id: UUID, to name: String) {
        modify(id) { $0.name = name }
    }

    func setNote(_ id: UUID, _ note: String) {
        modify(id) { $0.note = note }
    }

    /// Usunięcie logu - plik trafia do Kosza (da się odzyskać).
    func delete(_ id: UUID) {
        if activeID == id { activeID = nil }
        logs.removeAll { $0.id == id }
        let url = file(id)
        if (try? FileManager.default.trashItem(at: url, resultingItemURL: nil)) == nil {
            try? FileManager.default.removeItem(at: url)
        }
    }

    // MARK: Łączności

    /// Nowa łączność do aktywnego logu (z dopisaną uwagą logu). false - żaden log nie jest aktywny.
    @discardableResult
    func addToActive(_ qso: QSO) -> Bool {
        guard let id = activeID, logs.contains(where: { $0.id == id }) else { return false }
        modify(id) { log in
            var entry = qso
            let note = log.note.trimmingCharacters(in: .whitespaces)
            if !note.isEmpty, !entry.comment.contains(note) {
                entry.comment = entry.comment.isEmpty ? note : entry.comment + " " + note
            }
            log.qsos.append(entry)
            log.qsos.sort { $0.start > $1.start }
        }
        return true
    }

    func update(_ qso: QSO, in id: UUID) {
        modify(id) { log in
            guard let index = log.qsos.firstIndex(where: { $0.id == qso.id }) else { return }
            log.qsos[index] = qso
            log.qsos.sort { $0.start > $1.start }
        }
    }

    func qso(_ qsoID: UUID, in id: UUID) -> QSO? {
        logs.first { $0.id == id }?.qsos.first { $0.id == qsoID }
    }

    func delete(_ ids: Set<UUID>, in id: UUID) {
        modify(id) { $0.qsos.removeAll { ids.contains($0.id) } }
    }

    /// Uwaga logu dopisana do wszystkich łączności, które jej jeszcze nie mają.
    func applyNoteToAll(_ id: UUID) {
        modify(id) { log in
            let note = log.note.trimmingCharacters(in: .whitespaces)
            guard !note.isEmpty else { return }
            for index in log.qsos.indices where !log.qsos[index].comment.contains(note) {
                let comment = log.qsos[index].comment
                log.qsos[index].comment = comment.isEmpty ? note : comment + " " + note
            }
        }
    }

    // MARK: Zapis

    private func modify(_ id: UUID, _ change: (inout SideLog) -> Void) {
        guard let index = logs.firstIndex(where: { $0.id == id }) else { return }
        change(&logs[index])
        save(logs[index])
    }

    private func file(_ id: UUID) -> URL { folder.appendingPathComponent(id.uuidString + ".json") }

    private func save(_ log: SideLog) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted]
        if let data = try? encoder.encode(log) { try? data.write(to: file(log.id), options: .atomic) }
    }
}

// MARK: - Okno „Osobne logi”

struct SideLogsView: View {
    @ObservedObject var store = SideLogStore.shared
    @ObservedObject var qrz: QRZClient
    @ObservedObject var logbook: LogbookStore
    @State private var selectedLog: UUID?
    @State private var selection = Set<QSO.ID>()
    @State private var editing: QSO?
    @State private var renaming = ""
    @State private var confirmDeleteLog = false
    @State private var confirmDeleteQSOs = false
    @State private var info: String?

    private var log: SideLog? { selectedLog.flatMap { id in store.logs.first { $0.id == id } } }

    var body: some View {
        HSplitView {
            logList
                .frame(minWidth: 200, idealWidth: 230, maxWidth: 320)
            Group {
                if let log { detail(log) } else {
                    VStack(spacing: 10) {
                        Image(systemName: "book.pages").font(.largeTitle).foregroundStyle(.secondary)
                        Text(L("Utwórz albo wybierz osobny log")).foregroundStyle(.secondary)
                        Text(L("Osobny log to oddzielny plik łączności (np. wtorkowe RGR, aktywacja, próby): bez wysyłki do QRZ, LoTW, eQSL i innych serwisów, z eksportem do ADIF."))
                            .font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
                            .frame(maxWidth: 380)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(minWidth: 560)
        }
        .frame(minWidth: 820, minHeight: 460)
        .onAppear { selectedLog = selectedLog ?? store.activeID ?? store.logs.first?.id }
        .sheet(item: $editing) { qso in
            QSOEditView(qso: qso, qrz: qrz, fallbackMyGrid: logbook.myGrid,
                        onDelete: { if let id = selectedLog { store.delete([qso.id], in: id) } }) { edited in
                if let id = selectedLog { store.update(edited, in: id) }
            }
        }
    }

    // MARK: Lista logów

    private var logList: some View {
        VStack(spacing: 0) {
            List(selection: $selectedLog) {
                ForEach(store.logs) { item in
                    HStack {
                        Image(systemName: store.activeID == item.id ? "record.circle.fill" : "book.closed")
                            .foregroundStyle(store.activeID == item.id ? .red : .secondary)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(item.name).lineLimit(1)
                            Text(L("{1} QSO", item.qsos.count) + " · " + item.created.formatted(date: .abbreviated, time: .omitted))
                                .font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                    .tag(item.id)
                }
            }
            Divider()
            HStack {
                Button {
                    let log = store.create(name: "")
                    selectedLog = log.id
                } label: { Label(L("Nowy log"), systemImage: "plus") }
                Spacer()
                Button(role: .destructive) { confirmDeleteLog = true } label: { Image(systemName: "trash") }
                    .disabled(log == nil)
                    .help(L("Usuń log (plik trafia do Kosza)"))
            }
            .padding(8)
        }
        .confirmationDialog(L("Usunąć log „{1}”?", log?.name ?? ""), isPresented: $confirmDeleteLog) {
            Button(L("Usuń"), role: .destructive) {
                if let id = selectedLog { store.delete(id); selectedLog = store.logs.first?.id }
            }
        } message: {
            Text(L("Plik logu trafi do Kosza. Główny dziennik się nie zmienia."))
        }
    }

    // MARK: Wybrany log

    private func detail(_ log: SideLog) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                TextField(L("Nazwa"), text: Binding(get: { log.name }, set: { store.rename(log.id, to: $0) }))
                    .textFieldStyle(.roundedBorder)
                    .font(.title3)
                    .frame(maxWidth: 320)
                Spacer()
                Button {
                    exportADIF(log, onlySelected: false)
                } label: { Label(L("Eksportuj ADIF…"), systemImage: "square.and.arrow.up") }
                    .disabled(log.qsos.isEmpty)
            }
            Toggle(isOn: Binding(get: { store.activeID == log.id },
                                 set: { store.activeID = $0 ? log.id : nil })) {
                Text(L("Zapisuj tu łączności z okna głównego (zamiast do dziennika)")).bold()
            }
            .toggleStyle(.switch)
            .help(L("Formularz, FT8, CW, zawody i WSJT-X zapisują do tego logu. Dane stacji z QRZ / HamQTH pobierają się jak zawsze. Nic nie jest wysyłane do serwisów."))
            HStack(spacing: 8) {
                Text(L("Dopisz do uwag każdej łączności:")).font(.caption).foregroundStyle(.secondary)
                TextField(L("np. Sesja nr 12"), text: Binding(get: { log.note }, set: { store.setNote(log.id, $0) }))
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 200)
                Button(L("Dopisz do zapisanych")) { store.applyNoteToAll(log.id) }
                    .controlSize(.small)
                    .disabled(log.note.trimmingCharacters(in: .whitespaces).isEmpty || log.qsos.isEmpty)
                    .help(L("Dopisz tę uwagę także do łączności już zapisanych w logu"))
            }
            qsoTable(log)
            HStack(spacing: 8) {
                Button(L("Edytuj…")) { editing = log.qsos.first { selection.contains($0.id) } }
                    .disabled(selection.count != 1)
                Button(L("Usuń…")) { confirmDeleteQSOs = true }.disabled(selection.isEmpty)
                Button(L("Eksportuj zaznaczone…")) { exportADIF(log, onlySelected: true) }.disabled(selection.isEmpty)
                Spacer()
                if let info { Text(info).font(.caption).foregroundStyle(.secondary) }
                Text(L("Bez wysyłki do serwisów")).font(.caption).foregroundStyle(.orange)
            }
        }
        .padding(12)
        .confirmationDialog(L("Usunąć {1} QSO z logu?", selection.count), isPresented: $confirmDeleteQSOs) {
            Button(L("Usuń"), role: .destructive) { store.delete(selection, in: log.id); selection.removeAll() }
        }
        .onChange(of: selectedLog) { _ in selection.removeAll(); info = nil }
    }

    private static let dateFormat: DateFormatter = {
        let f = DateFormatter()
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()
    private static let timeFormat: DateFormatter = {
        let f = DateFormatter()
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "HH:mm"
        return f
    }()

    private func qsoTable(_ log: SideLog) -> some View {
        Table(log.qsos, selection: $selection) {
            TableColumn(L("Data i godzina (UTC)")) {
                Text(Self.dateFormat.string(from: $0.start) + "  " + Self.timeFormat.string(from: $0.start)).monospacedDigit()
            }
            .width(min: 110, ideal: 125)
            TableColumn(L("Znak")) { Text($0.call).bold() }
                .width(min: 70, ideal: 90)
            TableColumn(L("Pasmo")) { Text($0.band) }
                .width(min: 40, ideal: 50)
            TableColumn(L("Emisja")) { Text($0.modeLabel) }
                .width(min: 40, ideal: 55)
            TableColumn(L("Częstotliwość")) { Text(String(format: "%.4f", Double($0.freqHz) / 1e6)).monospacedDigit() }
                .width(min: 70, ideal: 85)
            TableColumn("RST") { Text($0.rstSent + " / " + $0.rstRcvd) }
                .width(min: 50, ideal: 60)
            TableColumn(L("Imię")) { Text($0.name) }
                .width(min: 50, ideal: 80)
            TableColumn("QTH") { Text($0.qth) }
                .width(min: 50, ideal: 90)
            TableColumn(L("Lokator")) { Text($0.grid) }
                .width(min: 50, ideal: 60)
            TableColumn(L("Uwagi")) { Text($0.comment) }
        }
        .contextMenu(forSelectionType: QSO.ID.self) { ids in
            Button(L("Edytuj…")) { editing = log.qsos.first { ids.contains($0.id) } }.disabled(ids.count != 1)
            Button(L("Eksportuj do ADIF…")) { selection = ids; exportADIF(log, onlySelected: true) }
            Divider()
            Button(L("Usuń…")) { selection = ids; confirmDeleteQSOs = true }
        } primaryAction: { ids in
            editing = log.qsos.first { ids.contains($0.id) }
        }
    }

    // MARK: Eksport

    private func exportADIF(_ log: SideLog, onlySelected: Bool) {
        let chosen = (onlySelected ? log.qsos.filter { selection.contains($0.id) } : log.qsos)
            .sorted { $0.start < $1.start }
        guard !chosen.isEmpty else { return }
        let panel = NSSavePanel()
        let safe = log.name.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-")
        panel.nameFieldStringValue = safe + ".adi"
        panel.message = L("Eksport {1} QSO do pliku ADIF", chosen.count)
        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            Task { @MainActor in
                do {
                    try ADIF.asciiFile(ADIF.export(chosen)).write(to: url, atomically: true, encoding: .ascii)
                    info = L("Wyeksportowano {1} QSO do {2}", chosen.count, url.lastPathComponent)
                } catch {
                    info = L("Eksport nie powiódł się: {1}", error.localizedDescription)
                }
            }
        }
    }
}

/// Pasek w oknie głównym, gdy łączności idą do osobnego logu.
struct SideLogBanner: View {
    @ObservedObject var store = SideLogStore.shared
    let open: () -> Void

    var body: some View {
        if let log = store.active {
            HStack(spacing: 8) {
                Image(systemName: "record.circle.fill").foregroundStyle(.red)
                Text(L("Zapis do osobnego logu „{1}” ({2} QSO) - bez wysyłki do serwisów", log.name, log.qsos.count))
                    .font(.callout.bold())
                if !log.note.isEmpty {
                    Text(L("uwagi: „{1}”", log.note)).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button(L("Pokaż log"), action: open).controlSize(.small)
                Button(L("Wróć do dziennika")) { store.activeID = nil }.controlSize(.small)
            }
            .padding(.horizontal, 10).padding(.vertical, 6)
            .background(Color.orange.opacity(0.18), in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.orange.opacity(0.6)))
        }
    }
}
