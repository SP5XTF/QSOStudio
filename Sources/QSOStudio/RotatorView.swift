import SwiftUI

// MARK: - Rotor: róża kierunków, panel, ustawienia, przyciski przy azymucie stacji

/// Róża kierunków: wskazanie anteny (niebieskie), cel obrotu (pomarańczowe), kierunek stacji (zielone).
/// Kliknięcie w różę obraca antenę na wskazany kierunek.
struct RotorCompass: View {
    @ObservedObject var rotator: RotatorController
    var stationBearing: Double?

    var body: some View {
        GeometryReader { geo in
            let size = min(geo.size.width, geo.size.height)
            let center = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2)
            let radius = size / 2 - 14
            ZStack {
                Canvas { ctx, _ in
                    let circle = Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius,
                                                        width: radius * 2, height: radius * 2))
                    ctx.fill(circle, with: .color(Color.primary.opacity(0.05)))
                    ctx.stroke(circle, with: .color(.secondary.opacity(0.6)), lineWidth: 1)
                    for deg in stride(from: 0, to: 360, by: 10) {
                        let long = deg % 30 == 0
                        let a = Self.point(center, radius, Double(deg))
                        let b = Self.point(center, radius - (long ? 10 : 5), Double(deg))
                        var tick = Path(); tick.move(to: a); tick.addLine(to: b)
                        ctx.stroke(tick, with: .color(.secondary.opacity(long ? 0.8 : 0.4)), lineWidth: long ? 1.5 : 1)
                    }
                    for (deg, label) in [(0, "N"), (90, "E"), (180, "S"), (270, "W")] {
                        ctx.draw(Text(label).font(.caption.bold()).foregroundColor(.secondary),
                                 at: Self.point(center, radius + 9, Double(deg)))
                    }
                    if let station = stationBearing {
                        var line = Path()
                        line.move(to: center)
                        line.addLine(to: Self.point(center, radius - 2, station))
                        ctx.stroke(line, with: .color(.green.opacity(0.8)), style: StrokeStyle(lineWidth: 2, dash: [3, 3]))
                    }
                    if let target = rotator.target {
                        var line = Path()
                        line.move(to: center)
                        line.addLine(to: Self.point(center, radius - 2, target))
                        ctx.stroke(line, with: .color(.orange), style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                    }
                    if let az = rotator.azimuth {
                        var needle = Path()
                        needle.move(to: center)
                        needle.addLine(to: Self.point(center, radius - 4, az))
                        ctx.stroke(needle, with: .color(.accentColor), style: StrokeStyle(lineWidth: 4, lineCap: .round))
                        // tył anteny (długa droga)
                        var back = Path()
                        back.move(to: center)
                        back.addLine(to: Self.point(center, radius * 0.35, az + 180))
                        ctx.stroke(back, with: .color(.accentColor.opacity(0.4)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    }
                    ctx.fill(Path(ellipseIn: CGRect(x: center.x - 4, y: center.y - 4, width: 8, height: 8)),
                             with: .color(.primary.opacity(0.7)))
                }
                Text(rotator.azimuth.map { String(format: "%03.0f°", $0) } ?? "---°")
                    .font(.system(size: max(14, size / 9), weight: .semibold, design: .monospaced))
                    .offset(y: radius * 0.45)
            }
            .contentShape(Rectangle())
            .gesture(SpatialTapGesture().onEnded { value in
                let dx = value.location.x - center.x, dy = value.location.y - center.y
                guard (dx * dx + dy * dy).squareRoot() > 10 else { return }
                var bearing: Double = atan2(Double(dx), Double(-dy)) * 180.0 / Double.pi
                if bearing < 0 { bearing += 360 }
                let rounded: Double = (bearing / 5.0).rounded() * 5.0      // co 5°
                rotator.rotate(to: rounded)
            })
            .help(L("Kliknij, aby obrócić antenę na ten kierunek (co 5°)"))
        }
        .aspectRatio(1, contentMode: .fit)
    }

    static func point(_ center: CGPoint, _ r: CGFloat, _ deg: Double) -> CGPoint {
        let rad = deg * .pi / 180
        return CGPoint(x: center.x + r * CGFloat(sin(rad)), y: center.y - r * CGFloat(cos(rad)))
    }
}

/// Panel „Rotor”: róża, wpisanie kierunku, krótka / długa droga do stacji z formularza, stop, park.
struct RotatorPanel: View {
    @ObservedObject var rotator: RotatorController
    @State private var bearingText = ""
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            RotorCompass(rotator: rotator, stationBearing: rotator.stationBearing)
                .frame(minWidth: 220, maxWidth: 360, minHeight: 220, maxHeight: 360)
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    Circle().fill(rotator.isReady ? Color.green : Color.secondary).frame(width: 8, height: 8)
                    Text(rotator.enabled ? (rotator.status.isEmpty ? L("Połączony") : rotator.status) : L("Rotor wyłączony"))
                        .font(.callout)
                }
                if !rotator.enabled {
                    Button(L("Włącz rotor…")) {
                        UserDefaults.standard.set(ConfigurationView.Section.rotator.rawValue, forKey: "config.section")
                        openWindow(id: "config")
                    }
                } else {
                    HStack {
                        TextField(L("Kierunek"), text: $bearingText, prompt: Text("°"))
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 70)
                            .onSubmit(rotateToText)
                        Button(L("Obróć")) { rotateToText() }
                            .keyboardShortcut(.defaultAction)
                            .disabled(Double(bearingText.replacingOccurrences(of: ",", with: ".")) == nil)
                    }
                    HStack(spacing: 6) {
                        ForEach([0, 45, 90, 135, 180, 225, 270, 315], id: \.self) { deg in
                            Button("\(deg)") { rotator.rotate(to: Double(deg)) }.controlSize(.small)
                        }
                    }
                    if let sp = rotator.stationBearing {
                        let call = rotator.stationCall
                        GroupBox {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(call.isEmpty ? L("Stacja z formularza") : call).font(.headline)
                                RotorBeamButtons(rotator: rotator, bearing: sp, compact: false)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    } else {
                        Text(L("Wpisz znak w formularzu dziennika - pojawią się przyciski obrotu na krótką i długą drogę."))
                            .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                    HStack {
                        Button(role: .destructive) { rotator.stop() } label: { Label(L("Stop"), systemImage: "stop.fill") }
                            .keyboardShortcut(".", modifiers: .command)
                        Button(L("Parkuj")) { rotator.park() }
                    }
                }
                Spacer()
            }
            .frame(minWidth: 240, alignment: .leading)
        }
        .padding(12)
    }

    private func rotateToText() {
        guard let value = Double(bearingText.replacingOccurrences(of: ",", with: ".")) else { return }
        rotator.rotate(to: value)
    }
}

/// Przyciski „SP” i „LP” obok azymutu stacji (formularz, karta stacji, panel rotora) - tylko gdy rotor połączony.
struct RotorBeamButtons: View {
    @ObservedObject var rotator: RotatorController
    let bearing: Double
    var compact = true

    var body: some View {
        if rotator.isReady {
            HStack(spacing: 4) {
                Button {
                    rotator.rotate(to: bearing)
                } label: {
                    Label(compact ? "SP" : L("Krótka droga {1}°", Int(bearing.rounded())), systemImage: "location.north.line.fill")
                }
                .help(L("Obróć antenę na krótką drogę ({1}°)", Int(bearing.rounded())))
                Button {
                    rotator.rotateLongPath(of: bearing)
                } label: {
                    Label(compact ? "LP" : L("Długa droga {1}°", Int(RotatorController.normalize(bearing + 180).rounded())),
                          systemImage: "arrow.uturn.backward")
                }
                .help(L("Obróć antenę na długą drogę ({1}°)", Int(RotatorController.normalize(bearing + 180).rounded())))
            }
            .controlSize(.small)
            .labelStyle(.titleAndIcon)
        }
    }
}

/// Ustawienia rotora (Konfiguracja → Rotor).
struct RotatorSettings: View {
    @ObservedObject var rotator: RotatorController
    @State private var ports: [String] = SerialPort.availablePorts()

    var body: some View {
        Form {
            Toggle(L("Rotor anteny włączony"), isOn: $rotator.enabled)
            Picker(L("Połączenie"), selection: $rotator.connection) {
                ForEach(RotatorController.Connection.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            if rotator.connection == .rotctld {
                HStack {
                    TextField(L("Adres"), text: $rotator.host, prompt: Text("127.0.0.1"))
                    TextField(L("Port"), value: $rotator.port, format: .number.grouping(.never))
                        .frame(width: 80)
                }
                Text(L("Hamlib rotctld, np. „rotctld -m 603 -r /dev/cu.usbserial-XXXX -s 9600” (port 4533). Działa też z rotctld na innym komputerze lub Raspberry Pi."))
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            } else {
                Picker(L("Sterownik"), selection: $rotator.modelID) {
                    ForEach(RotatorController.models) { Text($0.name).tag($0.id) }
                }
                .onChange(of: rotator.modelID) { id in
                    if let model = RotatorController.models.first(where: { $0.id == id }) { rotator.baud = model.baud }
                }
                HStack {
                    Picker(L("Port szeregowy"), selection: $rotator.serialPort) {
                        Text(L("– wybierz –")).tag("")
                        ForEach(ports, id: \.self) { Text($0).tag($0) }
                        if !rotator.serialPort.isEmpty, !ports.contains(rotator.serialPort) {
                            Text(rotator.serialPort).tag(rotator.serialPort)
                        }
                    }
                    Button { ports = SerialPort.availablePorts() } label: { Image(systemName: "arrow.clockwise") }
                        .help(L("Odśwież listę portów"))
                }
                Picker(L("Prędkość"), selection: $rotator.baud) {
                    ForEach([300, 600, 1200, 2400, 4800, 9600, 19200, 38400, 57600, 115200, 460800], id: \.self) {
                        Text("\($0)").tag($0)
                    }
                }
                Text(L("Wbudowana biblioteka Hamlib steruje rotorem wprost - bez osobnego rotctld. Port rotora musi być inny niż port CAT radia."))
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                Text(L("Poprawka kierunku"))
                TextField("", value: $rotator.offset, format: .number.precision(.fractionLength(0...1)))
                    .frame(width: 60)
                Text("°")
            }
            .help(L("Dodawana do wskazania rotora, gdy jego „0°” nie wskazuje północy geograficznej"))
            Picker(L("Zakres obrotu"), selection: $rotator.maxAzimuth) {
                Text("360°").tag(360.0)
                Text(L("450° (z nakładką)")).tag(450.0)
            }
            HStack {
                Button(rotator.connected ? L("Połącz ponownie") : L("Połącz")) { rotator.connect() }
                    .disabled(!rotator.enabled)
                Text(rotator.status).font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(maxWidth: 560, alignment: .leading)
    }
}
