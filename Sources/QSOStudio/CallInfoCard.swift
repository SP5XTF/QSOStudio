import SwiftUI
import AppKit
import CoreLocation

/// Karta oglądanej stacji: dane z QRZ, odległość i azymut od mojego lokatora, mapa z trasą.
struct CallInfoCard: View {
    /// Przybliżanie mapy stacji (przyciski + / − / widok startowy, kółko myszy).
    @StateObject private var mapZoom = MapZoomController()
    @ObservedObject var lookup: CallLookup
    @ObservedObject var qrz: QRZClient
    let myGrid: String
    let myCall: String

    private var home: CLLocationCoordinate2D? { Geo.coordinate(fromGrid: myGrid) }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            header
            StationMap(home: home,
                       homeLabel: myCall.isEmpty ? myGrid.uppercased() : myCall,
                       remote: lookup.position?.coordinate,
                       remoteLabel: remoteLabel,
                       dashed: lookup.position?.isCountryCenter ?? false,
                       zoom: mapZoom)
                .overlay(alignment: .topTrailing) { MapZoomButtons(controller: mapZoom) }
                .darkSurface()
                .frame(minHeight: 110, maxHeight: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 6))
            details
            HStack(spacing: 8) {
                Button(L("Szukaj w QRZ")) { lookup.request(lookup.call, using: qrz, gridHint: lookup.gridHint, force: true) }
                    .help(qrz.canLookup ? L("Pobierz dane stacji ponownie z QRZ.com / HamQTH")
                                        : L("Ustaw konto QRZ.com albo HamQTH w Profilu stacji"))
                    .buttonStyle(RigButtonStyle(height: 26, fontSize: 12))
                    .disabled(lookup.call.isEmpty || !qrz.canLookup)
                Button("QRZ.com") {
                    if let url = URL(string: "https://www.qrz.com/db/\(QRZClient.baseCall(lookup.call))") {
                        NSWorkspace.shared.open(url)
                    }
                }
                .buttonStyle(RigButtonStyle(height: 26, fontSize: 12))
                .disabled(lookup.call.isEmpty)
            }
            Text(statusText)
                .font(.system(size: 10))
                .foregroundStyle(isErrorPhase ? Theme.tx : Theme.dim)
                .lineLimit(4)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Theme.panelInner, in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.border))
    }

    // MARK: - Części

    /// Zdjęcie stacji z QRZ / HamQTH (jak w RUMlog): najechanie albo kliknięcie - powiększenie.
    @State private var showPhoto = false
    @State private var hoverTask: Task<Void, Never>?

    @ViewBuilder private var photo: some View {
        if let record = lookup.record, !record.imageURL.isEmpty, let url = URL(string: record.imageURL) {
            AsyncImage(url: url) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                ProgressView().controlSize(.small)
            }
            .frame(width: 72, height: 72)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(Theme.ink.opacity(0.15)))
            .contentShape(Rectangle())
            .onTapGesture { showPhoto.toggle() }
            .onHover { inside in
                hoverTask?.cancel()
                if inside {
                    // krótka zwłoka - przejechanie myszą obok nie otwiera podglądu
                    hoverTask = Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 400_000_000)
                        if !Task.isCancelled { showPhoto = true }
                    }
                } else {
                    showPhoto = false
                }
            }
            .popover(isPresented: $showPhoto, arrowEdge: .leading) {
                PhotoPreview(url: url, call: record.call, name: record.displayName)
            }
        }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 10) {
            headerText
            Spacer(minLength: 0)
            photo
        }
    }

    private var headerText: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(lookup.call.isEmpty ? "—" : lookup.call)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(Theme.text)
                if let place = lookup.record?.place, !place.isEmpty {
                    Text("— " + place)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.text)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
                if lookup.phase == .loading {
                    ProgressView().controlSize(.small)
                }
            }
            if let path = pathText {
                HStack(spacing: 8) {
                    Text(path)
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(Theme.accent)
                    if let home, let remote = lookup.position?.coordinate {
                        RotorBeamButtons(rotator: RotatorController.shared, bearing: Geo.bearing(home, remote))
                    }
                }
                if let note = lookup.position?.note {
                    Text(note)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Theme.header)
                }
            }
        }
    }

    private var details: some View {
        Grid(alignment: .leading, horizontalSpacing: 6, verticalSpacing: 3) {
            GridRow {
                label(L("Imię"))
                value(lookup.record?.displayName ?? "")
                label(L("Kraj"))
                value(lookup.record?.country ?? "")
            }
            GridRow {
                label("QTH")
                value(lookup.record.map { [$0.city, $0.state].filter { !$0.isEmpty }.joined(separator: ", ") } ?? "")
                label(L("Lokator"))
                value(lookup.grid.isEmpty ? "" : lookup.grid + (lookup.record?.grid.isEmpty == false ? "" : L(" (przybl.)")))
            }
            GridRow {
                label("Lat / Lon")
                value(lookup.coordinate.map { String(format: "%.3f, %.3f", $0.latitude, $0.longitude) } ?? "")
                label("DXCC / CQ / ITU")
                value(zonesText)
            }
        }
    }

    private func label(_ text: String) -> some View {
        Text(text).font(.system(size: 10, weight: .semibold)).foregroundStyle(Theme.header)
    }

    private func value(_ text: String) -> some View {
        Text(text.isEmpty ? "–" : text)
            .font(.system(size: 11))
            .foregroundStyle(Theme.text)
            .lineLimit(1)
            .truncationMode(.tail)
            .textSelection(.enabled)
    }

    // MARK: - Teksty

    /// Podpis stacji na mapie; przy położeniu przybliżonym z dopiskiem.
    private var remoteLabel: String {
        switch lookup.position?.source {
        case .town: return lookup.call + L(" (przybl.)")
        case .country: return lookup.call + L(" (środek kraju)")
        case .exact, nil: return lookup.call
        }
    }

    private var pathText: String? {
        guard let home, let remote = lookup.position?.coordinate else { return nil }
        let km = Geo.distanceKm(home, remote)
        let bearing = Geo.bearing(home, remote)
        let longPath = (bearing + 180).truncatingRemainder(dividingBy: 360)
        return String(format: "~ %.0f km / %.0f mi  •  %.0f° %@  •  LP %.0f°",
                      km, km * 0.621371, bearing, Geo.compass(bearing), longPath)
    }

    private var zonesText: String {
        guard let record = lookup.record else { return "" }
        let parts = [record.dxcc, record.cqZone, record.ituZone]
        return parts.allSatisfy(\.isEmpty) ? "" : parts.map { $0.isEmpty ? "–" : $0 }.joined(separator: " / ")
    }

    /// Dlaczego nie ma lokatora stacji i co z tym zrobić.
    private var missingLocatorText: String {
        if qrz.hasHamQTH { return L("Ta stacja nie ma lokatora w dostępnych danych QRZ i HamQTH.") }
        if qrz.limitedData {
            return L("QRZ bez subskrypcji XML nie podaje lokatora stacji. Dodaj w Profilu stacji bezpłatne konto HamQTH.com - uzupełni brakujące dane.")
        }
        return L("Ta stacja nie ma lokatora w QRZ. Bezpłatne konto HamQTH.com (Profil stacji) może uzupełnić brakujące dane.")
    }

    private var isErrorPhase: Bool {
        if case .failed = lookup.phase { return true }
        return false
    }

    private var statusText: String {
        var parts: [String] = []
        switch lookup.phase {
        case .idle: parts.append(L("Wpisz znak, aby zobaczyć dane stacji."))
        case .loading: parts.append(L("Szukam w QRZ…"))
        case .found:
            if lookup.coordinate == nil {
                parts.append(missingLocatorText)
            } else if qrz.limitedData {
                parts.append(L("QRZ bez subskrypcji XML: część danych jest niedostępna."))
            }
        case .notFound: parts.append(L("Znaku nie ma w QRZ."))
        case .noAccount:
            parts.append(L("Aby pobierać dane stacji, podaj w Profilu stacji login i hasło QRZ.com albo HamQTH. Klucz API z Usług online służy tylko do dziennika QRZ."))
        case .failed(let message):
            parts.append(message.hasPrefix("HamQTH") ? message : L("QRZ: {1}", message))
            if message.lowercased().contains("password") {
                parts.append(L("Sprawdź login i hasło w Profilu stacji (hasło do strony, nie klucz API)."))
            }
        }
        if home == nil { parts.append(L("Ustaw „Mój lokator” w oknie dziennika, aby liczyć odległość.")) }
        return parts.joined(separator: " ")
    }
}

/// Powiększone zdjęcie stacji: stały rozmiar podglądu (popover nie kurczy się do miniatury), obraz dopasowany.
private struct PhotoPreview: View {
    let url: URL
    let call: String
    let name: String

    var body: some View {
        VStack(spacing: 8) {
            AsyncImage(url: url) { phase in
                switch phase {
                case .success(let image):
                    image.resizable().scaledToFit()
                case .failure:
                    Label(L("Nie udało się wczytać zdjęcia"), systemImage: "photo.badge.exclamationmark")
                        .foregroundStyle(.secondary)
                default:
                    ProgressView()
                }
            }
            .frame(width: 520, height: 420)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            HStack {
                Text(call).font(.headline)
                if !name.isEmpty { Text(name).foregroundStyle(.secondary) }
                Spacer()
            }
        }
        .padding(12)
        .frame(width: 544)
    }
}
