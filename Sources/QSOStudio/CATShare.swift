import Foundation
import Network
import SwiftUI

/// CAT Share: serwer zgodny z Hamlib rigctld (127.0.0.1:4532) dla aktywnego radia QSO Studio.
/// WSJT-X, JTDX, programy do logów i inne sterują radiem przez QSO Studio, które pozostaje jedynym właścicielem
/// portu szeregowego. Przeniesiony z FT710Control (CAT Share) i podpięty do RigController - działa z każdym radiem.
///
/// Obsługiwane: częstotliwość, tryb, PTT (za zgodą), VFO (zawsze VFOA), split (tylko wyłączony), SWR i S-metr.
@MainActor
final class CATShareServer: ObservableObject {
    static let shared = CATShareServer()
    static let port = 4532

    @Published var enabledByUser = UserDefaults.standard.bool(forKey: "catShare.enabled") {
        didSet {
            UserDefaults.standard.set(enabledByUser, forKey: "catShare.enabled")
            enabledByUser ? start() : stop()
        }
    }
    /// Zgoda na kluczowanie radia przez programy zewnętrzne. Rozłączenie programu zawsze wysyła TX0.
    @Published var allowPTT = UserDefaults.standard.bool(forKey: "catShare.allowPTT") {
        didSet {
            UserDefaults.standard.set(allowPTT, forKey: "catShare.allowPTT")
            if !allowPTT { releaseAllPTT() }
        }
    }

    @Published private(set) var status = L("Wyłączony")
    @Published private(set) var clients = 0
    @Published private(set) var log: [String] = []

    private weak var rig: RigController?
    private var listener: NWListener?
    private var sessions: [ObjectIdentifier: Session] = [:]
    private let queue = DispatchQueue(label: "qsostudio.catshare")

    private final class Session {
        let connection: NWConnection
        var buffer = ""
        var pttOn = false
        var warnedNative = false
        init(connection: NWConnection) { self.connection = connection }
    }

    /// Przy starcie programu: radio do sterowania i serwer, jeśli był włączony.
    func attach(rig: RigController) {
        self.rig = rig
        if enabledByUser, listener == nil { start() }
    }

    // MARK: Nasłuch

    private func start() {
        guard listener == nil, let nwPort = NWEndpoint.Port(rawValue: UInt16(Self.port)) else { return }
        do {
            let params = NWParameters.tcp
            params.allowLocalEndpointReuse = true
            params.requiredInterfaceType = .loopback      // tylko ten Mac, nic z sieci
            let l = try NWListener(using: params, on: nwPort)
            l.stateUpdateHandler = { [weak self] state in
                Task { @MainActor in self?.listenerChanged(state) }
            }
            l.newConnectionHandler = { [weak self] connection in
                Task { @MainActor in self?.accept(connection) }
            }
            listener = l
            status = L("Uruchamianie…")
            l.start(queue: queue)
        } catch {
            listener = nil
            status = L("Błąd: {1}", error.localizedDescription)
        }
    }

    private func stop() {
        releaseAllPTT()
        for session in sessions.values { session.connection.cancel() }
        sessions.removeAll()
        clients = 0
        listener?.cancel()
        listener = nil
        status = L("Wyłączony")
    }

    private func listenerChanged(_ state: NWListener.State) {
        switch state {
        case .ready:
            status = L("Nasłuch 127.0.0.1:{1}", Self.port)
        case .failed(let error):
            // najczęściej port zajęty (działa rigctld albo FT710Control z włączonym CAT Share)
            listener?.cancel()
            listener = nil
            status = L("Błąd: {1} - czy port {2} nie jest zajęty?", error.localizedDescription, Self.port)
        default:
            break
        }
    }

    // MARK: Połączenia

    private func accept(_ connection: NWConnection) {
        let session = Session(connection: connection)
        let id = ObjectIdentifier(session)
        sessions[id] = session
        clients = sessions.count
        appendLog(L("+ klient {1}", "\(connection.endpoint)"))
        connection.stateUpdateHandler = { [weak self] state in
            switch state {
            case .failed, .cancelled:
                Task { @MainActor in self?.drop(id) }
            default:
                break
            }
        }
        connection.start(queue: queue)
        receive(id)
    }

    private func receive(_ id: ObjectIdentifier) {
        guard let session = sessions[id] else { return }
        session.connection.receive(minimumIncompleteLength: 1, maximumLength: 4096) { [weak self] data, _, isComplete, error in
            Task { @MainActor in
                guard let self else { return }
                if let data, !data.isEmpty { self.handle(data, id: id) }
                if isComplete || error != nil {
                    self.drop(id)
                } else {
                    self.receive(id)                              // kolejny odczyt po odpowiedzi - zachowana kolejność
                }
            }
        }
    }

    /// Rozłączenie klienta zwalnia PTT, które ten klient włączył.
    private func drop(_ id: ObjectIdentifier) {
        guard let session = sessions.removeValue(forKey: id) else { return }
        if session.pttOn {
            appendLog(L("! klient rozłączony podczas nadawania - TX0"))
            releasePTT(of: session)
        }
        session.connection.cancel()
        clients = sessions.count
        appendLog(L("− klient rozłączony"))
    }

    /// Radio przestaje nadawać dopiero, gdy żaden podłączony program nie trzyma PTT. Program, który sam nie
    /// włączył PTT, nie przerywa nadawania innego programu ani QSO Studio (niektóre wysyłają „T 0” cyklicznie).
    private func releasePTT(of session: Session) {
        guard session.pttOn else { return }
        session.pttOn = false
        if !sessions.values.contains(where: { $0 !== session && $0.pttOn }) {
            rig?.ptt(false)
        }
    }

    private func releaseAllPTT() {
        var any = false
        for session in sessions.values where session.pttOn {
            session.pttOn = false
            any = true
        }
        if any { rig?.ptt(false) }
    }

    private func handle(_ data: Data, id: ObjectIdentifier) {
        guard let session = sessions[id] else { return }
        session.buffer += String(decoding: data, as: UTF8.self)

        // Natywne komendy CAT Yaesu („FA;”) - program ma ustawiony model radia zamiast „Hamlib NET rigctl”.
        if !session.warnedNative, !session.buffer.contains(where: { $0.isNewline }),
           let range = session.buffer.range(of: "^[A-Z]{2}[0-9A-Z+\\-]{0,40};", options: .regularExpression) {
            session.warnedNative = true
            appendLog(L("Klient wysyła natywne komendy CAT ({1}) - w programie wybierz model radia „Hamlib NET rigctl”.",
                        String(session.buffer[range])))
            session.connection.cancel()
            return
        }

        var reply = ""
        var quit = false
        while let newline = session.buffer.firstIndex(where: { $0.isNewline }) {
            let line = session.buffer[..<newline].trimmingCharacters(in: .whitespaces)
            session.buffer.removeSubrange(...newline)
            if line.isEmpty { continue }
            if line == "q" || line == "Q" || line == "\\quit" { quit = true; break }
            reply += respond(to: line, session: session)
        }
        if session.buffer.count > 1024 { session.buffer = "" }

        let connection = session.connection
        if !reply.isEmpty || quit {
            connection.send(content: reply.isEmpty ? nil : Data(reply.utf8),
                            completion: .contentProcessed { _ in if quit { connection.cancel() } })
        }
    }

    // MARK: Protokół rigctld

    private static let aliases: [String: String] = [
        "\\get_freq": "f", "\\set_freq": "F", "\\get_mode": "m", "\\set_mode": "M",
        "\\get_vfo": "v", "\\set_vfo": "V", "\\get_ptt": "t", "\\set_ptt": "T",
        "\\get_split_vfo": "s", "\\set_split_vfo": "S", "\\get_split_freq": "i", "\\set_split_freq": "I",
        "\\get_split_mode": "x", "\\set_split_mode": "X", "\\get_level": "l", "\\set_level": "L"
    ]

    /// Kody trybów QSO Studio (jak Yaesu MD) <-> nazwy trybów Hamlib.
    private static let toHamlib: [String: String] = [
        "1": "LSB", "2": "USB", "3": "CW", "7": "CWR", "4": "FM", "B": "FM",
        "5": "AM", "D": "AM", "6": "RTTY", "9": "RTTYR",
        "8": "PKTLSB", "C": "PKTUSB", "A": "PKTFM"
    ]
    private static let fromHamlib: [String: String] = [
        "LSB": "1", "USB": "2", "CW": "3", "CWR": "7", "FM": "4", "AM": "5",
        "RTTY": "6", "RTTYR": "9", "PKTLSB": "8", "PKTUSB": "C", "PKTFM": "A", "FMN": "B", "PKTFMN": "A"
    ]

    private static let longNames: [String: String] = [
        "f": "get_freq", "F": "set_freq", "m": "get_mode", "M": "set_mode", "v": "get_vfo", "V": "set_vfo",
        "t": "get_ptt", "T": "set_ptt", "s": "get_split_vfo", "S": "set_split_vfo",
        "i": "get_split_freq", "I": "set_split_freq", "x": "get_split_mode", "X": "set_split_mode",
        "l": "get_level", "L": "set_level"
    ]
    private static let fieldLabels: [String: [String]] = [
        "f": ["Frequency"], "m": ["Mode", "Passband"], "v": ["VFO"], "t": ["PTT"], "s": ["Split", "TX VFO"],
        "i": ["TX Frequency"], "x": ["TX Mode", "TX Passband"], "l": ["Level Value"],
        "\\get_lock_mode": ["Locked mode"], "\\get_powerstat": ["Power Status"], "\\chk_vfo": ["ChkVFO"]
    ]

    /// Format rozszerzony: „get_freq:”, „Frequency: 14074000”, „RPRT 0”.
    private static func extended(command: String, raw: String, separator: String) -> String {
        let tokens = command.split(separator: " ").map(String.init)
        guard let first = tokens.first else { return raw }
        let cmd = aliases[first] ?? first
        let name = longNames[cmd] ?? (cmd.hasPrefix("\\") ? String(cmd.dropFirst()) : cmd)
        let args = tokens.dropFirst().joined(separator: " ")
        var parts = [args.isEmpty ? "\(name):" : "\(name): \(args)"]
        let lines = raw.split(separator: "\n").map(String.init)
        if raw.hasPrefix("RPRT") {
            parts.append(lines.first ?? "RPRT 0")
        } else {
            let labels = fieldLabels[cmd] ?? []
            for (i, value) in lines.enumerated() { parts.append(i < labels.count ? "\(labels[i]): \(value)" : value) }
            parts.append("RPRT 0")
        }
        return parts.joined(separator: separator) + "\n"
    }

    private static let ok = "RPRT 0\n"
    private static let invalid = "RPRT -1\n"        // RIG_EINVAL
    private static let notImplemented = "RPRT -4\n" // RIG_ENIMPL
    private static let ioError = "RPRT -6\n"        // RIG_EIO - radio nie jest połączone
    private static let rejected = "RPRT -9\n"       // RIG_ERJCTED - PTT niedozwolone

    private func respond(to line: String, session: Session) -> String {
        if let marker = line.first, "+;|,".contains(marker), line.count > 1 {
            let inner = String(line.dropFirst())
            return Self.extended(command: inner, raw: respond(to: inner, session: session),
                                 separator: marker == "+" ? "\n" : String(marker))
        }
        let tokens = line.split(separator: " ").map(String.init)
        guard let first = tokens.first else { return "" }
        let command = Self.aliases[first] ?? first
        let arg = tokens.count > 1 ? tokens[1] : nil

        switch command {
        case "\\chk_vfo": return "0\n"
        case "\\dump_state": return Self.dumpState
        case "\\get_lock_mode": return "0\n"
        case "\\set_lock_mode": return Self.ok
        case "\\get_powerstat": return "1\n"
        default: break
        }

        guard let rig, rig.isConnected else { return Self.ioError }

        switch command {
        case "f":
            return "\(rig.activeFreq)\n"
        case "F":
            guard let value = arg.flatMap({ Double($0) }), value > 0 else { return Self.invalid }
            let hz = Int(value.rounded())
            if hz != rig.activeFreq { rig.setFrequency(hz) }
            return Self.ok
        case "m", "x":
            let name = Self.toHamlib[rig.modeCode] ?? "USB"
            return "\(name)\n\(Self.passband(for: name))\n"
        case "M":
            guard let name = arg?.uppercased(), let code = Self.fromHamlib[name] else { return Self.invalid }
            if code != rig.modeCode { rig.setMode(code) }
            return Self.ok                                         // szerokość filtra jest pomijana
        case "X":
            return Self.ok
        case "v":
            return "VFOA\n"
        case "V":
            return Self.ok
        case "t":
            return (rig.transmitting || session.pttOn) ? "1\n" : "0\n"
        case "T":
            let on = (arg.flatMap({ Int($0) }) ?? 0) != 0
            if on {
                guard allowPTT else {
                    appendLog(L("! PTT odrzucone - włącz „Pozwól na PTT” w CAT Share"))
                    return Self.rejected
                }
                session.pttOn = true
                rig.ptt(true)
            } else {
                releasePTT(of: session)
            }
            return Self.ok
        case "s":
            return "0\nVFOA\n"
        case "S":
            return arg == "1" ? Self.notImplemented : Self.ok
        case "i":
            return "\(rig.activeFreq)\n"
        case "I":
            return Self.notImplemented
        case "l":
            guard let name = arg?.uppercased() else { return Self.invalid }
            switch name {
            case "SWR":
                return String(format: "%.2f\n", rig.meterSWR > 0 ? rig.meterSWR : 1.0)
            case "RFPOWER_METER_WATTS":
                return String(format: "%.1f\n", rig.meterWatts)
            case "STRENGTH":
                return "\(Int((rig.meters.signalDB ?? -54).rounded()))\n"
            default:
                return Self.notImplemented
            }
        case "L":
            return Self.notImplemented
        default:
            appendLog(L("? nieobsługiwane: {1}", line))
            return Self.notImplemented
        }
    }

    private static func passband(for mode: String) -> Int {
        switch mode {
        case "CW", "CWR": return 500
        case "AM": return 6000
        case "FM", "PKTFM": return 12000
        default: return 3000
        }
    }

    /// Opis możliwości „radia” dla Hamlib (protokół w wersji 0). Maska trybów 0x1dbf = AM, CW, USB, LSB, RTTY,
    /// FM, CWR, RTTYR, PKTLSB, PKTUSB, PKTFM. Poziomy odczytu: STRENGTH (0x40000000) i SWR (0x10000000).
    private static let dumpState = [
        "0", "2", "2",
        "30000.000000 1300000000.000000 0x1dbf -1 -1 0x3 0x1",
        "0 0 0 0 0 0 0",
        "0 0 0 0 0 0 0",
        "0x1dbf 1",
        "0 0",
        "0x1dbf 3000",
        "0x82 500",
        "0 0",
        "0", "0", "0", "0",
        "",
        "",
        "0x0", "0x0", "0x50000000", "0x0", "0x0", "0x0"
    ].joined(separator: "\n") + "\n"

    private func appendLog(_ line: String) {
        let time = DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium)
        log.append("\(time)  \(line)")
        if log.count > 40 { log.removeFirst(log.count - 40) }
    }
}

/// Konfiguracja → CAT Share - obserwuje tylko serwer (dziennik zapytań zmienia się często).
struct CATShareSection: View {
    @ObservedObject var share: CATShareServer

    var body: some View {
        GroupBox(L("CAT Share (WSJT-X, JTDX, logi)")) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 16) {
                    // Text(verbatim:) - inaczej SwiftUI sformatuje port jako „4 532"
                    Toggle(isOn: $share.enabledByUser) { Text(verbatim: L("Serwer rigctl 127.0.0.1:{1}", CATShareServer.port)) }
                    Toggle(L("Pozwól na PTT"), isOn: $share.allowPTT)
                        .help(L("Zgoda na kluczowanie radia przez programy zewnętrzne. Rozłączenie programu zawsze wysyła TX0."))
                    Spacer()
                    Text(Lr(share.status))
                        .font(.callout)
                        .foregroundStyle(isErrorStatus(share.status) ? .red : .secondary)
                    if share.clients > 0 {
                        Text(L("klienci: {1}", share.clients))
                            .font(.callout)
                            .foregroundStyle(Theme.green)
                    }
                }
                Text(verbatim: L("WSJT-X → Settings → Radio: Rig „Hamlib NET rigctl”, Network Server 127.0.0.1:{1}, PTT Method: CAT, Mode: Data/Pkt, Split Operation: Fake It.", CATShareServer.port))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(L("Programy sterują aktywnym radiem z paska radia (przy kilku radiach - tym, które obsługuje dane pasmo). Nie uruchamiaj jednocześnie rigctld ani CAT Share w FT710Control na tym samym porcie."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if !share.log.isEmpty {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 1) {
                            ForEach(Array(share.log.suffix(8).enumerated()), id: \.offset) { _, line in
                                Text(verbatim: line).font(.system(size: 11, design: .monospaced))
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(maxHeight: 140)
                }
            }
            .padding(6)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
