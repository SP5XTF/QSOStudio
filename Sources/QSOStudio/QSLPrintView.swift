import SwiftUI
import PDFKit
import UniformTypeIdentifiers

// MARK: - Panel „Druk QSL”

struct QSLPrintPanel: View {
    @ObservedObject var model: QSLPrintModel
    @ObservedObject var logbook: LogbookStore
    @State private var pdfData = Data()
    @State private var info = ""
    @State private var confirmMark = false

    var body: some View {
        let candidates = model.candidates(in: logbook)
        let items = model.items(in: logbook)
        HSplitView {
            VStack(alignment: .leading, spacing: 10) {
                settings
                queue(candidates)
                actions(items)
            }
            .padding(10)
            .frame(minWidth: 420, idealWidth: 480)
            PDFPreview(data: pdfData)
                .frame(minWidth: 320)
        }
        .task(id: previewKey(items)) {
            try? await Task.sleep(nanoseconds: 250_000_000)
            pdfData = items.isEmpty ? Data() : model.pdf(items: items, logbook: logbook)
        }
        .confirmationDialog(L("Oznaczyć {1} QSO jako wysłane?", items.reduce(0) { $0 + $1.qsos.count }),
                            isPresented: $confirmMark) {
            Button(L("Oznacz jako wysłane")) {
                model.markSent(items, in: logbook)
                info = L("Oznaczono jako wysłane (QSL_SENT=Y, QSLSDATE, QSL_SENT_VIA={1}).", model.sentVia)
            }
        } message: {
            Text(L("Pola QSL_SENT=Y, QSLSDATE (dziś) i QSL_SENT_VIA zostaną zapisane w dzienniku; łączności znikną z kolejki."))
        }
    }

    /// Klucz podglądu: zmiana kolejki albo ustawień odświeża PDF.
    private func previewKey(_ items: [QSLPrintModel.Item]) -> String {
        [model.formatID, "\(model.maxPerItem)", "\(model.startPosition)", model.message, "\(model.showFrequency)",
         "\(model.sortByCountry)", model.cardImagePath, "\(items.count)",
         items.map { $0.call + "\($0.qsos.count)" }.joined()].joined(separator: "|")
    }

    private var settings: some View {
        GroupBox {
            Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 6) {
                GridRow {
                    Text(L("Łączności")).foregroundStyle(.secondary)
                    HStack {
                        Picker("", selection: $model.source) {
                            ForEach(QSLPrintModel.Source.allCases) { Text($0.title).tag($0) }
                        }
                        .labelsHidden()
                        if model.source == .unsentSince {
                            DatePicker("", selection: $model.since, displayedComponents: .date).labelsHidden()
                        }
                    }
                }
                GridRow {
                    Text(L("Format")).foregroundStyle(.secondary)
                    Picker("", selection: $model.formatID) {
                        ForEach(QSLPrintModel.formats) { Text($0.name).tag($0.id) }
                    }
                    .labelsHidden()
                }
                GridRow {
                    Text(L("Na kartę")).foregroundStyle(.secondary)
                    HStack {
                        Stepper(L("do {1} QSO", model.maxPerItem), value: $model.maxPerItem, in: 1...(model.format.isCard ? 8 : 6))
                        if model.format.perPage > 1 {
                            Stepper(L("start od pozycji {1}", model.startPosition), value: $model.startPosition,
                                    in: 1...model.format.perPage)
                                .help(L("Pierwsza wolna etykieta na zaczętym arkuszu (1 = lewy górny róg, dalej wierszami)"))
                        }
                    }
                }
                GridRow {
                    Text(L("Komunikat")).foregroundStyle(.secondary)
                    TextField("", text: $model.message, prompt: Text("TNX QSO 73"))
                }
                GridRow {
                    Text(L("Opcje")).foregroundStyle(.secondary)
                    HStack {
                        Toggle(L("Częstotliwość zamiast pasma"), isOn: $model.showFrequency)
                        Toggle(L("Kolejność wg krajów (biuro)"), isOn: $model.sortByCountry)
                    }
                }
                if model.format.isCard {
                    GridRow {
                        Text(L("Tło karty")).foregroundStyle(.secondary)
                        HStack {
                            Text(model.cardImagePath.isEmpty ? L("brak") : (model.cardImagePath as NSString).lastPathComponent)
                                .lineLimit(1).truncationMode(.middle)
                            Button(L("Wybierz obraz…")) { chooseImage() }
                            if !model.cardImagePath.isEmpty {
                                Button(L("Usuń")) { model.cardImagePath = "" }
                            }
                        }
                    }
                }
            }
            .controlSize(.small)
        } label: { Label(L("Druk QSL"), systemImage: "printer") }
    }

    private func queue(_ candidates: [QSO]) -> some View {
        GroupBox {
            if candidates.isEmpty {
                Text(model.source == .requested
                     ? L("Brak łączności do wysłania. W dzienniku zaznacz łączności i wybierz z menu (prawy przycisk) „Do kolejki QSL (papier)”.")
                     : L("Brak niewysłanych łączności od tej daty."))
                    .font(.caption).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 60, alignment: .topLeading)
            } else {
                Table(candidates) {
                    TableColumn("") { q in
                        Toggle("", isOn: Binding(get: { !model.excluded.contains(q.id) },
                                                 set: { on in if on { model.excluded.remove(q.id) } else { model.excluded.insert(q.id) } }))
                            .labelsHidden()
                    }
                    .width(22)
                    TableColumn(L("Znak")) { q in Text(q.call).bold() }.width(min: 70, ideal: 90)
                    TableColumn(L("Data UTC")) { q in Text(Self.dayTime.string(from: q.start)).monospacedDigit() }
                        .width(min: 100, ideal: 110)
                    TableColumn(L("Pasmo / tryb")) { q in Text(q.band + " " + q.modeLabel) }.width(min: 60, ideal: 80)
                    TableColumn("via") { q in Text(q.extra["QSL_VIA"] ?? "") }.width(min: 40, ideal: 60)
                    TableColumn(L("Kraj")) { q in Text(q.country) }
                }
                .frame(minHeight: 160)
            }
        } label: {
            Text(L("Kolejka: {1} QSO", candidates.count - candidates.filter { model.excluded.contains($0.id) }.count))
        }
    }

    private func actions(_ items: [QSLPrintModel.Item]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Button { printPDF() } label: { Label(L("Drukuj…"), systemImage: "printer") }
                    .disabled(items.isEmpty)
                Button(L("Zapisz PDF…")) { savePDF() }
                    .disabled(items.isEmpty)
                Spacer()
                Picker(L("Wysłane przez"), selection: $model.sentVia) {
                    Text(L("biuro (B)")).tag("B")
                    Text(L("direct (D)")).tag("D")
                    Text(L("manager (M)")).tag("M")
                }
                .frame(width: 210)
                Button(L("Oznacz jako wysłane…")) { confirmMark = true }
                    .disabled(items.isEmpty)
            }
            Text(info.isEmpty
                 ? L("{1} kart / etykiet. Przy druku etykiet ustaw skalę 100% (bez dopasowania do strony).", items.count)
                 : info)
                .font(.caption).foregroundStyle(.secondary)
        }
        .controlSize(.small)
    }

    private static let dayTime: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return f
    }()

    // MARK: Akcje

    private func printPDF() {
        guard let document = PDFDocument(data: pdfData) else { return }
        let format = model.format
        let printInfo = NSPrintInfo.shared.copy() as? NSPrintInfo ?? NSPrintInfo()
        printInfo.paperSize = NSSize(width: format.pageW * QSLRenderer.mm, height: format.pageH * QSLRenderer.mm)
        printInfo.topMargin = 0; printInfo.bottomMargin = 0; printInfo.leftMargin = 0; printInfo.rightMargin = 0
        printInfo.horizontalPagination = .clip
        printInfo.verticalPagination = .clip
        printInfo.orientation = format.pageW > format.pageH ? .landscape : .portrait
        guard let operation = document.printOperation(for: printInfo, scalingMode: .pageScaleNone, autoRotate: false) else { return }
        operation.showsPrintPanel = true
        operation.showsProgressPanel = true
        operation.run()
        info = L("Wysłano do drukarki. Gdy wydruk jest dobry - „Oznacz jako wysłane”.")
    }

    private func savePDF() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.pdf]
        panel.nameFieldStringValue = "QSL-" + QSLPrintModel.adifDay.string(from: Date()) + ".pdf"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try pdfData.write(to: url)
            info = L("Zapisano {1}", url.lastPathComponent)
        } catch {
            info = error.localizedDescription
        }
    }

    private func chooseImage() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        model.cardImagePath = url.path
    }
}

/// Podgląd PDF (PDFKit).
struct PDFPreview: NSViewRepresentable {
    let data: Data

    func makeNSView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.backgroundColor = .underPageBackgroundColor
        return view
    }

    func updateNSView(_ view: PDFView, context: Context) {
        guard context.coordinator.last != data else { return }
        context.coordinator.last = data
        view.document = data.isEmpty ? nil : PDFDocument(data: data)
    }

    func makeCoordinator() -> Coordinator { Coordinator() }
    final class Coordinator { var last = Data() }
}
