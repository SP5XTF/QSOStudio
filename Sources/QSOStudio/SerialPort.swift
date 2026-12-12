import Foundation
import Darwin
import AppKit

enum SerialError: LocalizedError {
    case openFailed(String)
    case configFailed

    var errorDescription: String? {
        switch self {
        case .openFailed(let message): return L("Nie można otworzyć portu: {1}", message)
        case .configFailed: return L("Nie udało się skonfigurować portu")
        }
    }
}

/// Prosty, nieblokujący port szeregowy (termios) z odczytem przez DispatchSource.
final class SerialPort {
    private var fd: Int32 = -1
    private var source: DispatchSourceRead?
    private let queue = DispatchQueue(label: "qsostudio.serial")
    private var terminateObserver: NSObjectProtocol?
    var onData: (@Sendable (Data) -> Void)?

    /// Komenda wysyłana synchronicznie, gdy aplikacja jest zamykana z otwartym portem
    /// (np. "TX0;").
    var sendOnTerminate: String?
    /// To samo dla protokołów binarnych (Icom CI-V: 1C 00 00).
    var sendOnTerminateBytes: [UInt8]?

    init() {
        // queue: nil -> blok wykonuje się synchronicznie na wątku, który wysłał powiadomienie (główny).
        terminateObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification, object: nil, queue: nil
        ) { [weak self] _ in
            guard let self else { return }
            if let command = self.sendOnTerminate { self.writeNow(command) }
            if let bytes = self.sendOnTerminateBytes { self.writeNow(bytes: bytes) }
            self.close()
        }
    }

    deinit {
        if let terminateObserver { NotificationCenter.default.removeObserver(terminateObserver) }
        close()
    }

    /// Porty szeregowe widoczne w systemie (CP210x, FTDI, CH340, PL2303, USB CDC…). Pomijamy porty systemowe
    /// (Bluetooth, konsola debugowania), których żadne radio nie używa.
    static func availablePorts() -> [String] {
        let items = (try? FileManager.default.contentsOfDirectory(atPath: "/dev")) ?? []
        let skipped = ["Bluetooth", "debug-console", "wlan-debug", "BLTH"]
        return items
            .filter { name in name.hasPrefix("cu.") && !skipped.contains { name.contains($0) } }
            .sorted()
            .map { "/dev/" + $0 }
    }

    /// Linie DTR i RTS: w wielu radiach (i interfejsach) RTS albo DTR kluczuje nadajnik, więc domyślnie
    /// je wyłączamy; niektóre interfejsy CI-V są zasilane z tych linii - wtedy włączamy.
    func setControlLines(on: Bool) {
        queue.sync {
            guard fd >= 0 else { return }
            var bits: Int32 = 0x002 | 0x004                        // TIOCM_DTR | TIOCM_RTS
            let request: UInt = on ? 0x8004_746C : 0x8004_746B     // TIOCMBIS / TIOCMBIC
            _ = ioctl(fd, request, &bits)
        }
    }

    /// Jedna linia (DTR albo RTS) - PTT przez port CAT radia. false - port zamknięty albo sterownik odrzucił zmianę.
    func setLine(rts: Bool, on: Bool) -> Bool {
        queue.sync {
            guard fd >= 0 else { return false }
            var bit: Int32 = rts ? 0x004 : 0x002                  // TIOCM_RTS : TIOCM_DTR
            return ioctl(fd, on ? 0x8004_746C : 0x8004_746B, &bit) == 0
        }
    }

    var isOpen: Bool { queue.sync { fd >= 0 } }

    /// Bity stopu 1 albo 2 (Yaesu: 2), RTS/CTS - sprzętowa kontrola przepływu (Yaesu z „CAT RTS”).
    /// Port jest otwierany na wyłączność: drugi program (WSJT-X, flrig) nie otworzy go równocześnie,
    /// a jeśli już go ma - dostajemy czytelny błąd zamiast „radia, które nie odpowiada”.
    func open(path: String, baud: Int, stopBits: Int = 1, rtsCts: Bool = false) throws {
        close()

        let handle = Darwin.open(path, O_RDWR | O_NOCTTY | O_NONBLOCK)
        guard handle >= 0 else {
            if errno == EBUSY {
                throw SerialError.openFailed(L("port zajęty przez inny program (WSJT-X, flrig, rigctld?)"))
            }
            throw SerialError.openFailed(String(cString: strerror(errno)))
        }
        if ioctl(handle, 0x2000_740D) == -1 {                      // TIOCEXCL
            Darwin.close(handle)
            throw SerialError.openFailed(L("port zajęty przez inny program (WSJT-X, flrig, rigctld?)"))
        }

        var options = termios()
        guard tcgetattr(handle, &options) == 0 else {
            Darwin.close(handle)
            throw SerialError.configFailed
        }

        cfmakeraw(&options)
        options.c_cflag |= tcflag_t(CS8 | CLOCAL | CREAD)
        options.c_cflag &= ~tcflag_t(PARENB | CSTOPB | CRTSCTS) // 8N1, bez sprzętowego handshake
        if stopBits == 2 { options.c_cflag |= tcflag_t(CSTOPB) }
        if rtsCts { options.c_cflag |= tcflag_t(CRTSCTS) }
        cfsetspeed(&options, speed_t(baud))

        guard tcsetattr(handle, TCSANOW, &options) == 0 else {
            Darwin.close(handle)
            throw SerialError.configFailed
        }
        tcflush(handle, TCIOFLUSH)

        queue.sync { fd = handle; flowControl = rtsCts }

        let src = DispatchSource.makeReadSource(fileDescriptor: handle, queue: queue)
        src.setEventHandler { [weak self] in self?.readAvailable() }
        src.setCancelHandler { Darwin.close(handle) }
        src.resume()
        source = src
    }

    /// Zakolejkowane zapisy są wykonywane przed zamknięciem (ta sama kolejka szeregowa).
    func close() {
        queue.sync {
            source?.cancel()
            source = nil
            fd = -1
        }
    }

    /// Zapis asynchroniczny - normalna praca.
    func write(_ string: String) {
        let bytes = Array(string.utf8)
        queue.async { [weak self] in self?.writeAll(bytes) }
    }

    /// Zapis bajtów (protokoły binarne, np. Icom CI-V).
    func write(bytes: [UInt8]) {
        queue.async { [weak self] in self?.writeAll(bytes) }
    }

    func writeNow(bytes: [UInt8]) {
        queue.sync {
            writeAll(bytes)
            drain()
        }
    }

    /// Zapis synchroniczny z czekaniem na fizyczne wysłanie (tcdrain).
    /// Do sytuacji awaryjnych, np. TX0 przy zamykaniu aplikacji. Nie wołać z kolejki portu.
    func writeNow(_ string: String) {
        let bytes = Array(string.utf8)
        queue.sync {
            writeAll(bytes)
            drain()
        }
    }

    // MARK: - Kolejka portu

    /// Sprzętowa kontrola przepływu włączona (wtedy tcdrain mógłby czekać bez końca na CTS).
    private var flowControl = false

    private func drain() {
        guard fd >= 0 else { return }
        if flowControl { usleep(100_000) } else { tcdrain(fd) }
    }

    private func writeAll(_ bytes: [UInt8]) {
        guard fd >= 0 else { return }
        var offset = 0
        var retries = 0
        while offset < bytes.count {
            let n = bytes[offset...].withUnsafeBytes { Darwin.write(fd, $0.baseAddress, $0.count) }
            if n > 0 {
                offset += n
                retries = 0
            } else if n < 0 && errno == EAGAIN && retries < 500 {
                retries += 1
                usleep(1000)
            } else {
                break
            }
        }
    }

    private func readAvailable() {
        guard fd >= 0 else { return }
        var buffer = [UInt8](repeating: 0, count: 256)
        let n = Darwin.read(fd, &buffer, buffer.count)
        if n > 0 {
            onData?(Data(buffer[0..<n]))
        }
    }
}
