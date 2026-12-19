import SwiftUI
import UniformTypeIdentifiers

// MARK: - Okno „Raport dla testerów” (Pomoc → Raport dla testerów…)

struct TesterReportView: View {
    @State private var options = TesterReport.Options()
    @State private var files: [(name: String, bytes: Int)] = []
    @State private var result = ""
    @State private var working = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L("Raport dla testerów")).font(.title2.bold())
            Text(L("Jedna paczka ZIP do wysłania autorowi: opis problemu, dane środowiska, dzienniki programu i CAT, komunikaty Hamlib i raporty awarii. Hasła i klucze są maskowane; dziennik łączności nie jest dołączany."))
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: 4) {
                Text(L("Co się stało?")).font(.headline)
                TextEditor(text: $options.description)
                    .font(.body)
                    .frame(minHeight: 110)
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.3)))
                Text(L("Co robiłeś, czego się spodziewałeś, co się stało zamiast tego, o której mniej więcej godzinie."))
                    .font(.caption).foregroundStyle(.secondary)
            }

            HStack(spacing: 16) {
                Toggle(L("Raporty awarii z ostatnich 7 dni"), isOn: $options.includeCrashes)
                Toggle(L("Zrzut okna programu"), isOn: $options.includeScreenshot)
            }

            GroupBox {
                ScrollView {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(files, id: \.name) { file in
                            HStack {
                                Image(systemName: icon(file.name)).foregroundStyle(.secondary).frame(width: 18)
                                Text(file.name).font(.callout.monospaced())
                                Spacer()
                                Text(file.bytes > 0 ? ByteCountFormatter.string(fromByteCount: Int64(file.bytes), countStyle: .file) : "")
                                    .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(minHeight: 90, maxHeight: 160)
            } label: {
                Text(L("Zawartość paczki")).font(.caption.bold())
            }

            HStack {
                Button(L("Pokaż dzienniki w Finderze")) {
                    AppLog.flush()
                    NSWorkspace.shared.activateFileViewerSelecting([AppLog.app.url])
                }
                Spacer()
                if working { ProgressView().controlSize(.small) }
                Button(L("Zapisz raport…")) { save() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(working)
            }
            if !result.isEmpty {
                Text(result).font(.callout).foregroundStyle(.secondary).textSelection(.enabled)
            }
        }
        .padding(18)
        .frame(minWidth: 560, idealWidth: 620, minHeight: 520)
        .onAppear(perform: refresh)
        .onChange(of: options.includeCrashes) { _ in refresh() }
        .onChange(of: options.includeScreenshot) { _ in refresh() }
    }

    private func icon(_ name: String) -> String {
        if name.hasPrefix("awarie/") { return "exclamationmark.triangle" }
        if name.hasSuffix(".png") { return "photo" }
        if name.hasSuffix(".log") { return "doc.text" }
        return "info.circle"
    }

    private func refresh() {
        files = TesterReport.plannedFiles(options)
    }

    private func save() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.zip]
        panel.nameFieldStringValue = "QSO-Studio-raport-\(TesterReport.fileStamp()).zip"
        panel.directoryURL = FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask).first
        guard panel.runModal() == .OK, let url = panel.url else { return }
        working = true
        result = ""
        // zrzut okna i zbieranie plików na wątku głównym (AppKit), pakowanie trwa chwilę
        DispatchQueue.main.async {
            let error = TesterReport.build(options, to: url)
            working = false
            if let error {
                result = L("Nie udało się zapisać raportu: {1}", error)
            } else {
                result = L("Zapisano {1}. Wyślij ten plik autorowi (e-mail, WhatsApp, zgłoszenie na GitHubie).", url.lastPathComponent)
                NSWorkspace.shared.activateFileViewerSelecting([url])
            }
        }
    }
}
