import Foundation

/// PTT linią DTR albo RTS osobnego portu szeregowego (interfejs Digirig, SignaLink z USB-COM, drugi port radia).
/// Port otwierany przy pierwszym PTT i trzymany otwarty: macOS przy otwarciu podnosi DTR i RTS, więc ponowne
/// otwieranie przy każdym PTT kluczowałoby nadajnik na chwilę. Obie linie są zerowane od razu po otwarciu.
final class PTTLinePort {
    static let shared = PTTLinePort()
    private var descriptors: [String: Int32] = [:]

    private static let setBits: UInt = 0x8004_746C       // TIOCMBIS
    private static let clearBits: UInt = 0x8004_746B     // TIOCMBIC

    /// nil - linia przełączona; tekst - opis błędu.
    func set(path: String, rts: Bool, on: Bool) -> String? {
        guard !path.isEmpty else { return L("PTT: nie wybrano portu linii") }
        var fd = descriptors[path] ?? -1
        if fd < 0 {
            fd = Darwin.open(path, O_RDWR | O_NOCTTY | O_NONBLOCK)
            guard fd >= 0 else {
                return L("PTT: nie można otworzyć {1} ({2})", path, String(cString: strerror(errno)))
            }
            var both: Int32 = 0x002 | 0x004
            _ = ioctl(fd, Self.clearBits, &both)
            descriptors[path] = fd
        }
        var bit: Int32 = rts ? 0x004 : 0x002
        guard ioctl(fd, on ? Self.setBits : Self.clearBits, &bit) == 0 else {
            return L("PTT: linia {1} na {2} nie przełącza się", rts ? "RTS" : "DTR", path)
        }
        return nil
    }

    /// Zwolnienie wszystkich linii (zamknięcie programu, rozłączenie radia).
    func releaseAll() {
        for fd in descriptors.values {
            var both: Int32 = 0x002 | 0x004
            _ = ioctl(fd, Self.clearBits, &both)
        }
    }
}
