import Foundation
import Darwin

// MARK: - Rotor anteny: Hamlib rotctld (sieć) albo rotor podłączony do Maca (wbudowany Hamlib)

/// Rotor anteny. Dwa sposoby połączenia:
/// - **rotctld** (Hamlib, domyślnie 127.0.0.1:4533) - polecenia tekstowe `p` (pozycja), `P az el`, `S` (stop), `K` (park);
/// - **bezpośrednio** - wbudowana biblioteka Hamlib (`rot_init` / `rot_open` …) i port szeregowy rotora.
/// Pozycja odczytywana co sekundę; wszystkie operacje na osobnej kolejce (nie blokują interfejsu).
@MainActor
final class RotatorController: ObservableObject {
    static let shared = RotatorController()

    enum Connection: String, CaseIterable, Identifiable {
        case rotctld, hamlib
        var id: String { rawValue }
        var title: String { self == .rotctld ? L("rotctld (sieć)") : L("Bezpośrednio (port szeregowy)") }
    }

    /// Popularne sterowniki z Hamlib (numer modelu = 100 × backend + model, rotlist.h).
    struct Model: Identifiable, Hashable {
        let id: Int32
        let name: String
        let baud: Int
    }

    static let models: [Model] = [
        Model(id: 601, name: "Yaesu GS-232A", baud: 9600),
        Model(id: 603, name: "Yaesu GS-232B", baud: 9600),
        Model(id: 602, name: "Yaesu GS-232 (ogólny)", baud: 9600),
        Model(id: 901, name: "SPID Rot2Prog", baud: 600),
        Model(id: 902, name: "SPID Rot1Prog", baud: 1200),
        Model(id: 903, name: "SPID MD-01/MD-02 (Rot2Prog)", baud: 460800),
        Model(id: 201, name: "EasyComm I", baud: 9600),
        Model(id: 202, name: "EasyComm II", baud: 9600),
        Model(id: 204, name: "EasyComm III", baud: 9600),
        Model(id: 403, name: "Hy-Gain DCU-1 / DCU-1X", baud: 4800),
        Model(id: 405, name: "Green Heron RT-21", baud: 4800),
        Model(id: 404, name: "Easy-Rotor-Control (ERC)", baud: 4800),
        Model(id: 402, name: "Idiom Press RotorCard", baud: 4800),
        Model(id: 501, name: "SARtek-1", baud: 9600),
        Model(id: 1001, name: "M2 RC2800", baud: 9600),
        Model(id: 801, name: "Heathkit HD-1780", baud: 300),
        Model(id: 1701, name: "Prosistel D (azymut)", baud: 9600),
    ]

    // ustawienia
    @Published var enabled: Bool { didSet { d.set(enabled, forKey: "rot.enabled"); enabled ? connect() : disconnect() } }
    @Published var connection: Connection { didSet { d.set(connection.rawValue, forKey: "rot.connection") } }
    @Published var host: String { didSet { d.set(host, forKey: "rot.host") } }
    @Published var port: Int { didSet { d.set(port, forKey: "rot.port") } }
    @Published var modelID: Int32 { didSet { d.set(Int(modelID), forKey: "rot.model") } }
    @Published var serialPort: String { didSet { d.set(serialPort, forKey: "rot.serial") } }
    @Published var baud: Int { didSet { d.set(baud, forKey: "rot.baud") } }
    /// Poprawka kierunku anteny (°): gdy wskazanie rotora nie pokrywa się z północą geograficzną.
    @Published var offset: Double { didSet { d.set(offset, forKey: "rot.offset") } }
    /// Zakres obrotu (360° albo 450° dla rotorów z nakładką - wtedy wybierana jest krótsza droga).
    @Published var maxAzimuth: Double { didSet { d.set(maxAzimuth, forKey: "rot.maxAz") } }

    // stan
    @Published private(set) var connected = false
    @Published private(set) var azimuth: Double?          // kierunek anteny (po poprawce)
    @Published private(set) var target: Double?
    @Published private(set) var status = "" { didSet { if !status.isEmpty, status != oldValue { AppLog.info("Rotor", status) } } }
    /// Kierunek (krótka droga) i znak stacji z formularza dziennika - do przycisków w panelu rotora.
    @Published var stationBearing: Double?
    @Published var stationCall = ""

    var isReady: Bool { enabled && connected }

    private let d = UserDefaults.standard
    private let queue = DispatchQueue(label: "qsostudio.rotator")
    private var backend: RotorBackend?
    private var timer: Timer?
    private var failures = 0

    private init() {
        enabled = d.bool(forKey: "rot.enabled")
        connection = Connection(rawValue: d.string(forKey: "rot.connection") ?? "") ?? .rotctld
        host = d.string(forKey: "rot.host") ?? "127.0.0.1"
        port = d.object(forKey: "rot.port") as? Int ?? 4533
        modelID = Int32(d.object(forKey: "rot.model") as? Int ?? 603)
        serialPort = d.string(forKey: "rot.serial") ?? ""
        baud = d.object(forKey: "rot.baud") as? Int ?? 9600
        offset = d.object(forKey: "rot.offset") as? Double ?? 0
        maxAzimuth = d.object(forKey: "rot.maxAz") as? Double ?? 360
    }

    /// Przy starcie programu: połączenie, jeśli rotor był włączony.
    func start() { if enabled { connect() } }

    // MARK: Połączenie

    func connect() {
        disconnect()
        let backend: RotorBackend
        switch connection {
        case .rotctld:
            backend = RotctldBackend(host: host, port: UInt16(clamping: port))
        case .hamlib:
            guard !serialPort.isEmpty else { status = L("Wybierz port szeregowy rotora"); return }
            backend = HamlibRotorBackend(model: modelID, path: serialPort, baud: baud)
        }
        status = L("Łączenie…")
        queue.async { [weak self] in
            let error = backend.open()
            Task { @MainActor [weak self] in
                guard let self else { return }
                if let error {
                    self.status = error
                    self.connected = false
                    backend.close()
                    return
                }
                self.backend = backend
                self.connected = true
                self.failures = 0
                self.status = L("Połączony")
                self.startPolling()
            }
        }
    }

    func disconnect() {
        timer?.invalidate()
        timer = nil
        if let backend {
            queue.async { backend.close() }
        }
        backend = nil
        connected = false
        azimuth = nil
        target = nil
        if !enabled { status = "" }
    }

    private func startPolling() {
        timer?.invalidate()
        let t = Timer(timeInterval: 1, repeats: true) { [weak self] _ in Task { @MainActor [weak self] in self?.poll() } }
        RunLoop.main.add(t, forMode: .common)
        timer = t
        poll()
    }

    private func poll() {
        guard let backend else { return }
        queue.async { [weak self] in
            let position = backend.position()
            Task { @MainActor [weak self] in
                guard let self, self.backend === backend else { return }
                if let az = position {
                    self.failures = 0
                    self.azimuth = Self.normalize(az + self.offset)
                    if let target = self.target, abs(Self.difference(target, self.azimuth ?? target)) < 3 { self.target = nil }
                } else {
                    self.failures += 1
                    if self.failures >= 5 {
                        self.status = L("Rotor nie odpowiada - łączę ponownie")
                        self.connect()
                    }
                }
            }
        }
    }

    // MARK: Sterowanie

    /// Obrót anteny na kierunek (° geograficzne, 0 = północ).
    func rotate(to bearing: Double) {
        guard let backend, connected else { return }
        let wanted = Self.normalize(bearing)
        target = wanted
        // kierunek dla rotora (bez poprawki); przy 450°: wybór drogi bliższej obecnemu wskazaniu
        var raw = Self.normalize(wanted - offset)
        if maxAzimuth > 360, let current = azimuth.map({ Self.normalize($0 - offset) }) {
            let alternative = raw + 360
            if alternative <= maxAzimuth, abs(alternative - current) < abs(raw - current) { raw = alternative }
        }
        status = L("Obrót na {1}°", Int(wanted.rounded()))
        queue.async { [weak self] in
            let error = backend.setPosition(raw)
            if let error { Task { @MainActor [weak self] in self?.status = error } }
        }
    }

    func rotateLongPath(of bearing: Double) { rotate(to: bearing + 180) }

    func stop() {
        guard let backend else { return }
        target = nil
        status = L("Zatrzymany")
        queue.async { backend.stop() }
    }

    func park() {
        guard let backend else { return }
        status = L("Pozycja parkowania")
        queue.async { backend.park() }
    }

    nonisolated static func normalize(_ angle: Double) -> Double {
        let a = angle.truncatingRemainder(dividingBy: 360)
        return a < 0 ? a + 360 : a
    }

    /// Różnica kątów w zakresie -180…180.
    nonisolated static func difference(_ a: Double, _ b: Double) -> Double {
        var d = (a - b).truncatingRemainder(dividingBy: 360)
        if d > 180 { d -= 360 }
        if d < -180 { d += 360 }
        return d
    }
}

// MARK: - Backendy (wywoływane tylko na kolejce rotora)

protocol RotorBackend: AnyObject, Sendable {
    /// nil - połączono; tekst - błąd.
    func open() -> String?
    func close()
    func position() -> Double?
    func setPosition(_ azimuth: Double) -> String?
    func stop()
    func park()
}

/// Hamlib rotctld przez TCP: proste polecenia tekstowe, odpowiedź zakończona nową linią.
final class RotctldBackend: RotorBackend, @unchecked Sendable {
    private let host: String
    private let port: UInt16
    private var socket: Int32 = -1

    init(host: String, port: UInt16) {
        self.host = host
        self.port = port
    }

    func open() -> String? {
        var hints = addrinfo()
        hints.ai_family = AF_UNSPEC
        hints.ai_socktype = SOCK_STREAM
        hints.ai_protocol = IPPROTO_TCP
        var result: UnsafeMutablePointer<addrinfo>?
        guard getaddrinfo(host, String(port), &hints, &result) == 0, let first = result else {
            return L("rotctld: nieznany adres {1}", host)
        }
        defer { freeaddrinfo(result) }
        var info: UnsafeMutablePointer<addrinfo>? = first
        while let ai = info {
            let fd = Darwin.socket(ai.pointee.ai_family, ai.pointee.ai_socktype, ai.pointee.ai_protocol)
            if fd >= 0 {
                var timeout = timeval(tv_sec: 2, tv_usec: 0)
                setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &timeout, socklen_t(MemoryLayout<timeval>.size))
                setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &timeout, socklen_t(MemoryLayout<timeval>.size))
                var one: Int32 = 1
                setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &one, socklen_t(MemoryLayout<Int32>.size))
                if Darwin.connect(fd, ai.pointee.ai_addr, ai.pointee.ai_addrlen) == 0 {
                    socket = fd
                    // sprawdzenie, czy to rotctld (odpowiedź na „p”)
                    if position() == nil {
                        close()
                        return L("rotctld {1}:{2} nie podaje pozycji", host, Int(port))
                    }
                    return nil
                }
                Darwin.close(fd)
            }
            info = ai.pointee.ai_next
        }
        return L("rotctld: brak połączenia z {1}:{2} - czy rotctld jest uruchomiony?", host, Int(port))
    }

    func close() {
        if socket >= 0 { Darwin.close(socket) }
        socket = -1
    }

    /// Wysyła polecenie i czyta `lines` linii odpowiedzi.
    private func command(_ text: String, lines: Int) -> [String]? {
        guard socket >= 0 else { return nil }
        let data = Array((text + "\n").utf8)
        guard data.withUnsafeBufferPointer({ Darwin.send(socket, $0.baseAddress, $0.count, 0) }) == data.count else { return nil }
        var buffer = [UInt8](repeating: 0, count: 512)
        var collected = ""
        while collected.filter({ $0 == "\n" }).count < lines {
            let n = Darwin.recv(socket, &buffer, buffer.count, 0)
            guard n > 0 else { return nil }
            collected += String(decoding: buffer[0..<n], as: UTF8.self)
            if collected.hasPrefix("RPRT") { break }               // błąd zamiast danych
        }
        return collected.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
    }

    func position() -> Double? {
        guard let reply = command("p", lines: 2), let first = reply.first, !first.hasPrefix("RPRT"),
              let az = Double(first.replacingOccurrences(of: ",", with: ".")) else { return nil }
        return az
    }

    func setPosition(_ azimuth: Double) -> String? {
        guard let reply = command(String(format: "P %.1f 0", azimuth), lines: 1) else { return L("rotctld: brak odpowiedzi") }
        if let line = reply.first, line.hasPrefix("RPRT"), line != "RPRT 0" { return L("rotctld: błąd {1}", line) }
        return nil
    }

    func stop() { _ = command("S", lines: 1) }
    func park() { _ = command("K", lines: 1) }
}

/// Rotor przez wbudowaną bibliotekę Hamlib (rot_*), port szeregowy Maca.
final class HamlibRotorBackend: RotorBackend, @unchecked Sendable {
    private let model: Int32
    private let path: String
    private let baud: Int
    private var rot: OpaquePointer?

    init(model: Int32, path: String, baud: Int) {
        self.model = model
        self.path = path
        self.baud = baud
    }

    func open() -> String? {
        guard let lib = HamlibLibrary.shared else { return L("Brak biblioteki Hamlib w programie") }
        guard let rotInit = lib.rotInit, let rotOpen = lib.rotOpen, let lookup = lib.rotTokenLookup,
              let setConf = lib.rotSetConf else { return L("Ta wersja Hamlib nie obsługuje rotorów") }
        guard let handle = rotInit(model) else { return L("Hamlib nie zna rotora o numerze {1}", Int(model)) }
        func conf(_ name: String, _ value: String) {
            let token = name.withCString { lookup(handle, $0) }
            if token != 0 { _ = value.withCString { setConf(handle, token, $0) } }
        }
        conf("rot_pathname", path)
        conf("serial_speed", String(baud))
        let result = rotOpen(handle)
        guard result == 0 else {
            _ = lib.rotCleanup?(handle)
            let message = lib.rigError(result).map { String(cString: $0) } ?? "\(result)"
            return L("Rotor: {1} ({2})", message, path)
        }
        rot = handle
        return nil
    }

    func close() {
        guard let rot, let lib = HamlibLibrary.shared else { return }
        _ = lib.rotClose?(rot)
        _ = lib.rotCleanup?(rot)
        self.rot = nil
    }

    func position() -> Double? {
        guard let rot, let get = HamlibLibrary.shared?.rotGetPosition else { return nil }
        var az: Float = 0, el: Float = 0
        return get(rot, &az, &el) == 0 ? Double(az) : nil
    }

    func setPosition(_ azimuth: Double) -> String? {
        guard let rot, let lib = HamlibLibrary.shared, let set = lib.rotSetPosition else { return L("Rotor nie jest połączony") }
        let result = set(rot, Float(azimuth), 0)
        guard result == 0 else { return L("Rotor: {1}", lib.rigError(result).map { String(cString: $0) } ?? "\(result)") }
        return nil
    }

    func stop() {
        guard let rot else { return }
        _ = HamlibLibrary.shared?.rotStop?(rot)
    }

    func park() {
        guard let rot else { return }
        _ = HamlibLibrary.shared?.rotPark?(rot)
    }
}
