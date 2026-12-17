import Foundation
import Darwin

// Wbudowany Hamlib: biblioteka libhamlib wczytywana w czasie działania (dlopen) - dowolne z ponad 300 radiostacji
// Hamlib bez osobnego programu rigctld. Na podstawie CAT2RIG (SP5XTF, MIT): HamlibLibrary.swift, HamlibRig.swift.

/// Model z biblioteki Hamlib (`rigctl -l`).
struct HamlibModelInfo: Identifiable, Hashable {
    let id: Int              // numer modelu Hamlib
    let manufacturer: String
    let name: String
    /// 0 alpha, 1 untested, 2 beta, 3 stable, 4 buggy
    let status: Int

    var displayName: String { manufacturer + " " + name }
    var statusName: String { ["Alpha", "Untested", "Beta", "Stable", "Buggy"][min(max(status, 0), 4)] }
}

/// Biblioteka Hamlib. Szuka kolejno:
/// 1. zmiennej środowiskowej QSOSTUDIO_HAMLIB (pełna ścieżka),
/// 2. Contents/Frameworks/libhamlib.4.dylib w aplikacji (dołącza ją ./build_app.sh),
/// 3. vendor/hamlib/lib w katalogu projektu (swift run, Xcode),
/// 4. Homebrew (/opt/homebrew/lib, /usr/local/lib).
/// Nie znaleziona - `shared` jest nil, a program działa na własnych sterownikach.
///
/// Typy zgodne z Hamlib 4.x (rig.h): rig_model_t = uint32, vfo_t = unsigned int, freq_t = double,
/// rmode_t = uint64, pbwidth_t = long, setting_t = uint64, ptt_t = int, vfo_op_t = int (enum).
final class HamlibLibrary: @unchecked Sendable {
    static let vfoCurrent: UInt32 = 1 << 29              // RIG_VFO_CURR
    static let passbandNoChange: Int = -1                // RIG_PASSBAND_NOCHANGE
    static let debugErr: Int32 = 2, debugTrace: Int32 = 5
    /// NET rigctl (2) - połączenie z samym sobą; do sieci służy osobny sterownik rigctld.
    static let hiddenModels: Set<Int> = [2]

    typealias RigPtr = OpaquePointer
    typealias ListCallback = @convention(c) (UnsafeRawPointer?, UnsafeMutableRawPointer?) -> Int32

    // Funkcje wymagane
    let rigInit: @convention(c) (UInt32) -> RigPtr?
    let rigOpen: @convention(c) (RigPtr?) -> Int32
    let rigClose: @convention(c) (RigPtr?) -> Int32
    let rigCleanup: @convention(c) (RigPtr?) -> Int32
    let rigTokenLookup: @convention(c) (RigPtr?, UnsafePointer<CChar>?) -> Int
    let rigSetConf: @convention(c) (RigPtr?, Int, UnsafePointer<CChar>?) -> Int32
    let rigSetFreq: @convention(c) (RigPtr?, UInt32, Double) -> Int32
    let rigGetFreq: @convention(c) (RigPtr?, UInt32, UnsafeMutablePointer<Double>?) -> Int32
    let rigSetMode: @convention(c) (RigPtr?, UInt32, UInt64, Int) -> Int32
    let rigGetMode: @convention(c) (RigPtr?, UInt32, UnsafeMutablePointer<UInt64>?, UnsafeMutablePointer<Int>?) -> Int32
    let rigSetPTT: @convention(c) (RigPtr?, UInt32, Int32) -> Int32
    let rigParseMode: @convention(c) (UnsafePointer<CChar>?) -> UInt64
    let rigStrRMode: @convention(c) (UInt64) -> UnsafePointer<CChar>?
    let rigSetDebug: @convention(c) (Int32) -> Void
    let rigSetDebugFile: @convention(c) (UnsafeMutablePointer<FILE>?) -> UnsafeMutablePointer<FILE>?
    let rigLoadAllBackends: @convention(c) () -> Int32
    let rigListForeach: @convention(c) (ListCallback?, UnsafeMutableRawPointer?) -> Int32
    let rigError: @convention(c) (Int32) -> UnsafePointer<CChar>?
    /// value_t to unia 16-bajtowa - przy odczycie przekazujemy wskaźnik na bufor.
    let rigGetLevel: @convention(c) (RigPtr?, UInt32, UInt64, UnsafeMutableRawPointer?) -> Int32
    let rigHasGetLevel: @convention(c) (RigPtr?, UInt64) -> UInt64
    let rigParseLevel: @convention(c) (UnsafePointer<CChar>?) -> UInt64

    // Funkcje dodatkowe (nil - funkcja niedostępna w tej wersji biblioteki)
    let rigGetPTT: (@convention(c) (RigPtr?, UInt32, UnsafeMutablePointer<Int32>?) -> Int32)?
    /// rig_set_level przyjmuje value_t przez wartość: 16-bajtowa unia z liczbą całkowitą, float i wskaźnikiem
    /// idzie w dwóch rejestrach całkowitych (arm64 i x86_64) - stąd dwa UInt64.
    let rigSetLevel: (@convention(c) (RigPtr?, UInt32, UInt64, UInt64, UInt64) -> Int32)?
    let rigParseFunc: (@convention(c) (UnsafePointer<CChar>?) -> UInt64)?
    let rigGetFunc: (@convention(c) (RigPtr?, UInt32, UInt64, UnsafeMutablePointer<Int32>?) -> Int32)?
    let rigSetFunc: (@convention(c) (RigPtr?, UInt32, UInt64, Int32) -> Int32)?
    let rigParseVfoOp: (@convention(c) (UnsafePointer<CChar>?) -> Int32)?
    let rigVfoOp: (@convention(c) (RigPtr?, UInt32, Int32) -> Int32)?
    let rigParseVfo: (@convention(c) (UnsafePointer<CChar>?) -> UInt32)?
    let rigSetVfo: (@convention(c) (RigPtr?, UInt32) -> Int32)?
    let rigSendMorse: (@convention(c) (RigPtr?, UInt32, UnsafePointer<CChar>?) -> Int32)?
    let rigStopMorse: (@convention(c) (RigPtr?, UInt32) -> Int32)?
    // Praca przez satelity: split (vfo, split_t, tx_vfo), częstotliwość i tryb nadawania, ton CTCSS (dziesiąte Hz)
    let rigSetSplitVfo: (@convention(c) (RigPtr?, UInt32, Int32, UInt32) -> Int32)?
    let rigSetSplitFreq: (@convention(c) (RigPtr?, UInt32, Double) -> Int32)?
    let rigSetSplitMode: (@convention(c) (RigPtr?, UInt32, UInt64, Int) -> Int32)?
    let rigSetCtcssTone: (@convention(c) (RigPtr?, UInt32, UInt32) -> Int32)?
    // Przemiennik: kierunek przesunięcia (0 brak, 1 minus, 2 plus), przesunięcie (shortfreq_t), ton TSQL
    let rigSetRptrShift: (@convention(c) (RigPtr?, UInt32, Int32) -> Int32)?
    let rigSetRptrOffs: (@convention(c) (RigPtr?, UInt32, Int) -> Int32)?
    let rigSetCtcssSql: (@convention(c) (RigPtr?, UInt32, UInt32) -> Int32)?
    // Rotory anteny (rot_*): opcjonalne - starsze biblioteki mogą ich nie mieć.
    let rotInit: (@convention(c) (Int32) -> RigPtr?)?
    let rotOpen: (@convention(c) (RigPtr?) -> Int32)?
    let rotClose: (@convention(c) (RigPtr?) -> Int32)?
    let rotCleanup: (@convention(c) (RigPtr?) -> Int32)?
    let rotTokenLookup: (@convention(c) (RigPtr?, UnsafePointer<CChar>?) -> Int)?
    let rotSetConf: (@convention(c) (RigPtr?, Int, UnsafePointer<CChar>?) -> Int32)?
    let rotSetPosition: (@convention(c) (RigPtr?, Float, Float) -> Int32)?
    let rotGetPosition: (@convention(c) (RigPtr?, UnsafeMutablePointer<Float>?, UnsafeMutablePointer<Float>?) -> Int32)?
    let rotStop: (@convention(c) (RigPtr?) -> Int32)?
    let rotPark: (@convention(c) (RigPtr?) -> Int32)?

    let path: String
    /// np. "Hamlib 4.7.2"
    let version: String
    private let handle: UnsafeMutableRawPointer
    /// Hamlib nie jest bezpieczny wielowątkowo na poziomie globalnym (lista modeli, debug).
    let globalLock = NSLock()

    static let shared: HamlibLibrary? = {
        for path in candidatePaths() {
            if let library = HamlibLibrary(path: path) { return library }
        }
        return nil
    }()

    static func candidatePaths() -> [String] {
        var paths: [String] = []
        if let env = ProcessInfo.processInfo.environment["QSOSTUDIO_HAMLIB"], !env.isEmpty { paths.append(env) }
        if let frameworks = Bundle.main.privateFrameworksURL {
            paths.append(frameworks.appendingPathComponent("libhamlib.4.dylib").path)
        }
        // swift run / Xcode: vendor/hamlib w katalogu projektu (Sources/QSOStudio/Hamlib.swift -> ../../..)
        let projectRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        paths.append(projectRoot.appendingPathComponent("vendor/hamlib/lib/libhamlib.4.dylib").path)
        paths += ["/opt/homebrew/lib/libhamlib.4.dylib", "/usr/local/lib/libhamlib.4.dylib",
                  "/opt/homebrew/lib/libhamlib.dylib", "/usr/local/lib/libhamlib.dylib"]
        return paths
    }

    init?(path: String) {
        guard FileManager.default.fileExists(atPath: path),
              let h = dlopen(path, RTLD_NOW | RTLD_LOCAL) else { return nil }

        func sym<T>(_ name: String, _ type: T.Type) -> T? {
            guard let p = dlsym(h, name) else { return nil }
            return unsafeBitCast(p, to: type)
        }

        guard
            let rigInit = sym("rig_init", (@convention(c) (UInt32) -> RigPtr?).self),
            let rigOpen = sym("rig_open", (@convention(c) (RigPtr?) -> Int32).self),
            let rigClose = sym("rig_close", (@convention(c) (RigPtr?) -> Int32).self),
            let rigCleanup = sym("rig_cleanup", (@convention(c) (RigPtr?) -> Int32).self),
            let rigTokenLookup = sym("rig_token_lookup", (@convention(c) (RigPtr?, UnsafePointer<CChar>?) -> Int).self),
            let rigSetConf = sym("rig_set_conf", (@convention(c) (RigPtr?, Int, UnsafePointer<CChar>?) -> Int32).self),
            let rigSetFreq = sym("rig_set_freq", (@convention(c) (RigPtr?, UInt32, Double) -> Int32).self),
            let rigGetFreq = sym("rig_get_freq",
                                 (@convention(c) (RigPtr?, UInt32, UnsafeMutablePointer<Double>?) -> Int32).self),
            let rigSetMode = sym("rig_set_mode", (@convention(c) (RigPtr?, UInt32, UInt64, Int) -> Int32).self),
            let rigGetMode = sym("rig_get_mode",
                                 (@convention(c) (RigPtr?, UInt32, UnsafeMutablePointer<UInt64>?,
                                                  UnsafeMutablePointer<Int>?) -> Int32).self),
            let rigSetPTT = sym("rig_set_ptt", (@convention(c) (RigPtr?, UInt32, Int32) -> Int32).self),
            let rigParseMode = sym("rig_parse_mode", (@convention(c) (UnsafePointer<CChar>?) -> UInt64).self),
            let rigStrRMode = sym("rig_strrmode", (@convention(c) (UInt64) -> UnsafePointer<CChar>?).self),
            let rigSetDebug = sym("rig_set_debug", (@convention(c) (Int32) -> Void).self),
            let rigSetDebugFile = sym("rig_set_debug_file",
                                      (@convention(c) (UnsafeMutablePointer<FILE>?) -> UnsafeMutablePointer<FILE>?).self),
            let rigLoadAllBackends = sym("rig_load_all_backends", (@convention(c) () -> Int32).self),
            let rigListForeach = sym("rig_list_foreach",
                                     (@convention(c) (ListCallback?, UnsafeMutableRawPointer?) -> Int32).self),
            let rigError = sym("rigerror", (@convention(c) (Int32) -> UnsafePointer<CChar>?).self),
            let rigGetLevel = sym("rig_get_level",
                                  (@convention(c) (RigPtr?, UInt32, UInt64, UnsafeMutableRawPointer?) -> Int32).self),
            let rigHasGetLevel = sym("rig_has_get_level", (@convention(c) (RigPtr?, UInt64) -> UInt64).self),
            let rigParseLevel = sym("rig_parse_level", (@convention(c) (UnsafePointer<CChar>?) -> UInt64).self)
        else {
            dlclose(h)
            return nil
        }

        handle = h
        self.path = path
        self.rigInit = rigInit
        self.rigOpen = rigOpen
        self.rigClose = rigClose
        self.rigCleanup = rigCleanup
        self.rigTokenLookup = rigTokenLookup
        self.rigSetConf = rigSetConf
        self.rigSetFreq = rigSetFreq
        self.rigGetFreq = rigGetFreq
        self.rigSetMode = rigSetMode
        self.rigGetMode = rigGetMode
        self.rigSetPTT = rigSetPTT
        self.rigParseMode = rigParseMode
        self.rigStrRMode = rigStrRMode
        self.rigSetDebug = rigSetDebug
        self.rigSetDebugFile = rigSetDebugFile
        self.rigLoadAllBackends = rigLoadAllBackends
        self.rigListForeach = rigListForeach
        self.rigError = rigError
        self.rigGetLevel = rigGetLevel
        self.rigHasGetLevel = rigHasGetLevel
        self.rigParseLevel = rigParseLevel

        rigGetPTT = sym("rig_get_ptt", (@convention(c) (RigPtr?, UInt32, UnsafeMutablePointer<Int32>?) -> Int32).self)
        rigSetLevel = sym("rig_set_level", (@convention(c) (RigPtr?, UInt32, UInt64, UInt64, UInt64) -> Int32).self)
        rigParseFunc = sym("rig_parse_func", (@convention(c) (UnsafePointer<CChar>?) -> UInt64).self)
        rigGetFunc = sym("rig_get_func",
                         (@convention(c) (RigPtr?, UInt32, UInt64, UnsafeMutablePointer<Int32>?) -> Int32).self)
        rigSetFunc = sym("rig_set_func", (@convention(c) (RigPtr?, UInt32, UInt64, Int32) -> Int32).self)
        rigParseVfoOp = sym("rig_parse_vfo_op", (@convention(c) (UnsafePointer<CChar>?) -> Int32).self)
        rigVfoOp = sym("rig_vfo_op", (@convention(c) (RigPtr?, UInt32, Int32) -> Int32).self)
        rigParseVfo = sym("rig_parse_vfo", (@convention(c) (UnsafePointer<CChar>?) -> UInt32).self)
        rigSetVfo = sym("rig_set_vfo", (@convention(c) (RigPtr?, UInt32) -> Int32).self)
        rigSendMorse = sym("rig_send_morse", (@convention(c) (RigPtr?, UInt32, UnsafePointer<CChar>?) -> Int32).self)
        rigStopMorse = sym("rig_stop_morse", (@convention(c) (RigPtr?, UInt32) -> Int32).self)
        rigSetSplitVfo = sym("rig_set_split_vfo", (@convention(c) (RigPtr?, UInt32, Int32, UInt32) -> Int32).self)
        rigSetSplitFreq = sym("rig_set_split_freq", (@convention(c) (RigPtr?, UInt32, Double) -> Int32).self)
        rigSetSplitMode = sym("rig_set_split_mode", (@convention(c) (RigPtr?, UInt32, UInt64, Int) -> Int32).self)
        rigSetCtcssTone = sym("rig_set_ctcss_tone", (@convention(c) (RigPtr?, UInt32, UInt32) -> Int32).self)
        rigSetRptrShift = sym("rig_set_rptr_shift", (@convention(c) (RigPtr?, UInt32, Int32) -> Int32).self)
        rigSetRptrOffs = sym("rig_set_rptr_offs", (@convention(c) (RigPtr?, UInt32, Int) -> Int32).self)
        rigSetCtcssSql = sym("rig_set_ctcss_sql", (@convention(c) (RigPtr?, UInt32, UInt32) -> Int32).self)
        rotInit = sym("rot_init", (@convention(c) (Int32) -> RigPtr?).self)
        rotOpen = sym("rot_open", (@convention(c) (RigPtr?) -> Int32).self)
        rotClose = sym("rot_close", (@convention(c) (RigPtr?) -> Int32).self)
        rotCleanup = sym("rot_cleanup", (@convention(c) (RigPtr?) -> Int32).self)
        rotTokenLookup = sym("rot_token_lookup", (@convention(c) (RigPtr?, UnsafePointer<CChar>?) -> Int).self)
        rotSetConf = sym("rot_set_conf", (@convention(c) (RigPtr?, Int, UnsafePointer<CChar>?) -> Int32).self)
        rotSetPosition = sym("rot_set_position", (@convention(c) (RigPtr?, Float, Float) -> Int32).self)
        rotGetPosition = sym("rot_get_position",
                             (@convention(c) (RigPtr?, UnsafeMutablePointer<Float>?, UnsafeMutablePointer<Float>?) -> Int32).self)
        rotStop = sym("rot_stop", (@convention(c) (RigPtr?) -> Int32).self)
        rotPark = sym("rot_park", (@convention(c) (RigPtr?) -> Int32).self)

        // `const char hamlib_version[]` - adres symbolu to sam tekst
        if let v = dlsym(h, "hamlib_version") {
            version = String(cString: v.assumingMemoryBound(to: CChar.self))
        } else {
            version = "Hamlib"
        }

        // Komunikaty Hamlib do ~/Library/Logs/QSO Studio/hamlib.log (zwykle tylko błędy).
        if let file = Self.openLogFile() { _ = rigSetDebugFile(file) }
        rigSetDebug(Self.debugErr)
        _ = rigLoadAllBackends()
        // rotory dopiero po ustawieniu poziomu i pliku logu (inaczej rejestracja modeli trafia na stderr)
        if let loadRot = sym("rot_load_all_backends", (@convention(c) () -> Int32).self) { _ = loadRot() }
    }

    static let logURL: URL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Logs/QSO Studio/hamlib.log")

    private static func openLogFile() -> UnsafeMutablePointer<FILE>? {
        try? FileManager.default.createDirectory(at: logURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        if let size = (try? FileManager.default.attributesOfItem(atPath: logURL.path))?[.size] as? Int, size > 5_000_000 {
            try? FileManager.default.removeItem(at: logURL)
        }
        guard let fp = fopen(logURL.path, "a") else { return nil }
        setlinebuf(fp)
        return fp
    }

    /// Wszystkie modele Hamlib, wg producenta i nazwy.
    lazy var models: [HamlibModelInfo] = {
        globalLock.lock(); defer { globalLock.unlock() }
        let box = HamlibModelBox()
        let context = Unmanaged.passUnretained(box).toOpaque()
        // struct rig_caps zaczyna się od: rig_model_t (u32), model_name, mfg_name, version, copyright,
        // enum status - stały początek we wszystkich wersjach 4.x (offsety 0, 8, 16, 24, 32, 40).
        _ = rigListForeach({ caps, data in
            guard let caps, let data else { return 1 }
            let box = Unmanaged<HamlibModelBox>.fromOpaque(data).takeUnretainedValue()
            let model = Int(caps.load(as: UInt32.self))
            let name = caps.load(fromByteOffset: 8, as: UnsafePointer<CChar>?.self)
            let maker = caps.load(fromByteOffset: 16, as: UnsafePointer<CChar>?.self)
            let status = Int(caps.load(fromByteOffset: 40, as: Int32.self))
            if let name, let maker {
                box.items.append(HamlibModelInfo(id: model, manufacturer: String(cString: maker),
                                                 name: String(cString: name), status: status))
            }
            return 1                                                // != 0: dalej
        }, context)
        return box.items
            .filter { !Self.hiddenModels.contains($0.id) }
            .sorted { ($0.manufacturer.lowercased(), $0.name.lowercased(), $0.id)
                    < ($1.manufacturer.lowercased(), $1.name.lowercased(), $1.id) }
    }()

    func model(_ id: Int) -> HamlibModelInfo? { models.first { $0.id == id } }

    /// Ostatnia linia komunikatu błędu Hamlib (rigerror zwraca też ślad debugowania).
    func errorText(_ code: Int32) -> String {
        guard let p = rigError(code) else { return "RPRT \(code)" }
        return String(cString: p).split(whereSeparator: \.isNewline).last.map(String.init) ?? "RPRT \(code)"
    }

    func level(_ name: String) -> UInt64 { name.withCString { rigParseLevel($0) } }
    func function(_ name: String) -> UInt64 { rigParseFunc.map { f in name.withCString { f($0) } } ?? 0 }
    func vfoOp(_ name: String) -> Int32 { rigParseVfoOp.map { f in name.withCString { f($0) } } ?? 0 }
    func vfo(_ name: String) -> UInt32 { rigParseVfo.map { f in name.withCString { f($0) } } ?? 0 }

    /// Numery modeli Hamlib dla radiostacji z listy QSO Studio (wg CAT2RIG / Hamlib 4.7).
    static let knownModels: [String: Int] = [
        "IC-706MKIIG": 3011, "IC-718": 3013, "IC-746PRO": 3046, "IC-756PROIII": 3057, "IC-7000": 3060,
        "IC-7200": 3061, "IC-7410": 3067, "IC-7600": 3063, "IC-9100": 3068, "IC-7100": 3070, "IC-7300": 3073,
        "IC-705": 3085, "IC-9700": 3081, "IC-7610": 3078, "G90": 3088, "X6100": 3087, "X5105": 3089, "X108G": 3076,
        "FT-991": 1035, "FT-891": 1036, "FT-710": 1049, "FTDX10": 1042, "FTDX101": 1040, "FTDX5000": 1032,
        "FTDX3000": 1037, "FTDX1200": 1034, "FT-2000": 1029, "FT-950": 1028, "FT-450": 1046,
        "FT-817": 1020, "FT-857": 1022, "FT-897": 1023, "FTX-1": 1840,   // FTX-1: Hamlib 4.7 (alpha)
        "TS-590": 2031, "TS-480": 2028, "TS-2000": 2014, "K2": 2021, "K3": 2029, "KX3": 2045, "K4": 2047,
        "QDX": 2052, "uSDX": 2055
    ]

    /// Numer Hamlib dla nazwy modelu z listy (np. „Icom IC-7300” -> 3073); dłuższe nazwy mają pierwszeństwo
    /// („FTDX101” przed „FTDX10”, „IC-7300MK2” nie ma własnego numeru - jak IC-7300).
    static func knownModel(for model: String) -> Int? {
        knownModels.sorted { $0.key.count > $1.key.count }.first { model.contains($0.key) }?.value
    }
}

private final class HamlibModelBox {
    var items: [HamlibModelInfo] = []
}

// MARK: - Sterownik

/// Uchwyt radia Hamlib - używany tylko na kolejce sterownika.
private final class HamlibHandle: @unchecked Sendable {
    var rig: OpaquePointer?
}

/// Co radio podaje przez Hamlib (sprawdzane raz po otwarciu).
private struct HamlibCapabilities: Sendable {
    var strength = false, swr = false, watts = false, powerFraction = false, rfPower = false, tuner = false
}

/// Radio przez wbudowany Hamlib. Wywołania Hamlib blokują (czekają na radio), więc idą na osobnej kolejce;
/// wyniki wracają na główny wątek przez onReading. Komendy mają pierwszeństwo przed odpytywaniem.
@MainActor
final class HamlibDriver: RigDriver {
    let profile: RigProfile
    var onReading: ((RigReading) -> Void)?
    var onLog: ((String) -> Void)?
    var onFailure: ((String) -> Void)?
    var onToken: ((String) -> Void)?

    private let queue = DispatchQueue(label: "qsostudio.hamlib", qos: .userInitiated)
    private let library = HamlibLibrary.shared
    private let handle = HamlibHandle()
    private var polling = false
    private var pendingCommands = 0
    private var opened = false
    private var capabilities = HamlibCapabilities()

    init(profile: RigProfile) { self.profile = profile }

    func open() throws {
        guard let library else {
            throw SerialError.openFailed(L("biblioteka Hamlib nie jest dostępna - zbuduj program przez ./build_app.sh albo zainstaluj: brew install hamlib"))
        }
        let model = profile.hamlibModel ?? 0
        guard model > 0 else { throw SerialError.openFailed(L("wybierz model radia w Hamlib")) }
        let profile = self.profile, handle = self.handle
        // bity stopu i RTS/CTS tylko gdy ustawione ręcznie - inaczej zostają wartości Hamlib dla modelu
        let port = profile.port, baud = profile.baud, stopBits = profile.stopBitsSetting, rtsCts = profile.rtsCtsSetting
        let civ = profile.hamlibCivAddress ? profile.civAddress : nil
        onLog?(L("! Hamlib {1}: model {2} ({3})", library.version, model, library.model(model)?.displayName ?? "?"))
        // otwarcie może trwać kilka sekund (Hamlib ponawia próby) - nie na głównym wątku
        queue.async { [weak self] in
            guard let rig = library.rigInit(UInt32(model)) else {
                Task { @MainActor in self?.onFailure?(L("Hamlib nie zna modelu {1}", model)) }
                return
            }
            func conf(_ name: String, _ value: String) {
                let token = library.rigTokenLookup(rig, name)
                guard token != 0 else { return }                        // parametr nieznany dla tego modelu
                _ = library.rigSetConf(rig, token, value)
            }
            if !port.isEmpty { conf("rig_pathname", port) }
            conf("serial_speed", String(baud))
            if let stopBits { conf("stop_bits", String(stopBits)) }
            if let rtsCts { conf("serial_handshake", rtsCts ? "Hardware" : "None") }
            conf("ptt_type", "RIG")
            if let civ { conf("civaddr", String(civ)) }                    // dziesiętnie (Hamlib: atoi)
            let rc = library.rigOpen(rig)
            guard rc == 0 else {
                let message = library.errorText(rc)
                _ = library.rigCleanup(rig)
                Task { @MainActor in self?.onFailure?(L("Hamlib: {1}", message)) }
                return
            }
            var caps = HamlibCapabilities()
            func has(_ name: String) -> Bool {
                let level = library.level(name)
                return level != 0 && library.rigHasGetLevel(rig, level) != 0
            }
            caps.strength = has("STRENGTH")
            caps.swr = has("SWR")
            caps.watts = has("RFPOWER_METER_WATTS")
            caps.powerFraction = has("RFPOWER_METER")
            caps.rfPower = has("RFPOWER")
            caps.tuner = library.rigGetFunc != nil && library.function("TUNER") != 0
            handle.rig = rig
            let result = caps
            Task { @MainActor in
                guard let self else { return }
                self.capabilities = result
                self.opened = true
                self.onLog?(L("! Hamlib: radio otwarte"))
            }
        }
    }

    func close() {
        opened = false
        guard let library else { return }
        let handle = self.handle
        queue.sync {
            guard let rig = handle.rig else { return }
            _ = library.rigSetPTT(rig, HamlibLibrary.vfoCurrent, 0)       // zawsze kończ nadawanie
            _ = library.rigClose(rig)
            _ = library.rigCleanup(rig)
            handle.rig = nil
        }
    }

    // MARK: Odpytywanie

    func poll(meters: Bool, slow: Bool) {
        guard opened, !polling, pendingCommands == 0, let library else { return }
        polling = true
        let handle = self.handle, caps = capabilities, rated = Double(profile.ratedPower)
        queue.async { [weak self] in
            var reading = RigReading()
            if let rig = handle.rig {
                var freq: Double = 0
                if library.rigGetFreq(rig, HamlibLibrary.vfoCurrent, &freq) == 0, freq > 0 {
                    reading.freqHz = Int(freq.rounded())
                }
                var mode: UInt64 = 0
                var width = 0
                if library.rigGetMode(rig, HamlibLibrary.vfoCurrent, &mode, &width) == 0, mode != 0,
                   let name = library.rigStrRMode(mode) {
                    reading.mode = HamlibDriver.mode(String(cString: name).uppercased())
                }
                if let getPTT = library.rigGetPTT {
                    var ptt: Int32 = 0
                    if getPTT(rig, HamlibLibrary.vfoCurrent, &ptt) == 0 { reading.transmitting = ptt != 0 }
                }
                if meters {
                    if caps.swr, let swr: Float = HamlibDriver.level(library, rig, "SWR") { reading.swr = Double(swr) }
                    if caps.watts, let watts: Float = HamlibDriver.level(library, rig, "RFPOWER_METER_WATTS") {
                        reading.watts = Double(watts)
                    } else if caps.powerFraction, let fraction: Float = HamlibDriver.level(library, rig, "RFPOWER_METER") {
                        reading.watts = Double(fraction) * rated
                    }
                } else if caps.strength, let db: Int32 = HamlibDriver.level(library, rig, "STRENGTH") {
                    reading.signalDB = Double(db)
                }
                if slow {
                    if caps.rfPower, let power: Float = HamlibDriver.level(library, rig, "RFPOWER") {
                        reading.powerSetting = Int((Double(power) * rated).rounded())
                    }
                    if caps.tuner, let getFunc = library.rigGetFunc {
                        var status: Int32 = 0
                        if getFunc(rig, HamlibLibrary.vfoCurrent, library.function("TUNER"), &status) == 0 {
                            reading.tunerOn = status != 0
                        }
                    }
                }
            }
            let result = reading
            Task { @MainActor in
                guard let self else { return }
                self.polling = false
                if result.freqHz != nil || result.mode != nil { self.onReading?(result) }
            }
        }
    }

    /// rig_get_level: value_t to 16-bajtowa unia - czytamy z niej Int32 albo Float.
    nonisolated private static func level<T>(_ library: HamlibLibrary, _ rig: OpaquePointer, _ name: String) -> T? {
        let which = library.level(name)
        guard which != 0 else { return nil }
        var buffer: (UInt64, UInt64) = (0, 0)
        let rc = withUnsafeMutableBytes(of: &buffer) { library.rigGetLevel(rig, HamlibLibrary.vfoCurrent, which, $0.baseAddress) }
        guard rc == 0 else { return nil }
        return withUnsafeBytes(of: &buffer) { $0.load(as: T.self) }
    }

    /// rig_set_level z wartością float (np. RFPOWER 0…1) albo int (np. KEYSPD).
    nonisolated private static func setLevel(_ library: HamlibLibrary, _ rig: OpaquePointer, _ name: String,
                                              float: Float? = nil, int: Int32? = nil) -> Int32 {
        guard let set = library.rigSetLevel else { return -11 }                // RIG_ENAVAIL
        let which = library.level(name)
        guard which != 0 else { return -11 }
        let low: UInt64 = float.map { UInt64($0.bitPattern) } ?? UInt64(UInt32(bitPattern: int ?? 0))
        return set(rig, HamlibLibrary.vfoCurrent, which, low, 0)
    }

    nonisolated static func mode(_ name: String) -> RigMode? {
        switch name {
        case "LSB": return .lsb
        case "USB": return .usb
        case "CW": return .cwU
        case "CWR": return .cwL
        case "AM", "AMS", "SAM": return .am
        case "FM", "WFM", "FMN": return .fm
        case "RTTY": return .rttyL
        case "RTTYR": return .rttyU
        case "PKTLSB": return .dataL
        case "PKTUSB": return .dataU
        case "PKTFM": return .dataFM
        default: return nil
        }
    }

    // MARK: Komendy

    /// Komenda na kolejce Hamlib (przed odpytywaniem); błąd trafia do dziennika CAT.
    private func command(_ label: String, log: Bool = true,
                         _ body: @escaping @Sendable (HamlibLibrary, OpaquePointer) -> Int32) {
        guard opened, let library else { return }
        if log { onLog?("→ Hamlib: " + label) }
        pendingCommands += 1
        let handle = self.handle
        queue.async { [weak self] in
            var message: String?
            if let rig = handle.rig {
                let rc = body(library, rig)
                if rc != 0 { message = library.errorText(rc) }
            }
            let error = message
            Task { @MainActor in
                guard let self else { return }
                self.pendingCommands -= 1
                if let error { self.onLog?("← Hamlib: " + label + ": " + error) }
            }
        }
    }

    func setFrequency(_ hz: Int) {
        command(L("częstotliwość {1} Hz", hz), log: false) { lib, rig in lib.rigSetFreq(rig, HamlibLibrary.vfoCurrent, Double(hz)) }
    }

    func setMode(_ mode: RigMode, hz: Int) {
        let name: String
        switch mode {
        case .lsb: name = "LSB"
        case .usb: name = "USB"
        case .cwU: name = "CW"
        case .cwL: name = "CWR"
        case .am, .amN: name = "AM"
        case .fm, .fmN: name = "FM"
        case .rttyL: name = "RTTY"
        case .rttyU: name = "RTTYR"
        case .dataL: name = "PKTLSB"
        case .dataU: name = "PKTUSB"
        case .dataFM: name = "PKTFM"
        }
        command(L("tryb {1}", mode.label)) { lib, rig in
            let code = name.withCString { lib.rigParseMode($0) }
            guard code != 0 else { return -1 }
            return lib.rigSetMode(rig, HamlibLibrary.vfoCurrent, code, HamlibLibrary.passbandNoChange)
        }
    }

    /// PTT: włączenie w kolejce, wyłączenie synchronicznie - radio nie może zostać na nadawaniu
    /// (zamykanie programu, limit czasu, cofnięta zgoda).
    func ptt(_ on: Bool) {
        guard opened, let library else { return }
        onLog?(on ? "→ Hamlib: TX" : "→ Hamlib: RX")
        if on {
            command("TX", log: false) { lib, rig in lib.rigSetPTT(rig, HamlibLibrary.vfoCurrent, 1) }
        } else {
            let handle = self.handle
            queue.sync {
                guard let rig = handle.rig else { return }
                _ = library.rigSetPTT(rig, HamlibLibrary.vfoCurrent, 0)
            }
        }
    }

    var hasPowerMeter: Bool { capabilities.watts || capabilities.powerFraction }

    func setPower(_ watts: Int) {
        let fraction = Float(min(max(watts, 1), profile.ratedPower)) / Float(profile.ratedPower)
        command(L("moc {1} W", watts)) { lib, rig in HamlibDriver.setLevel(lib, rig, "RFPOWER", float: fraction) }
    }

    func setTuner(_ on: Bool) {
        command(on ? L("tuner włączony") : L("tuner wyłączony")) { lib, rig in
            guard let set = lib.rigSetFunc else { return -11 }
            return set(rig, HamlibLibrary.vfoCurrent, lib.function("TUNER"), on ? 1 : 0)
        }
    }

    private func vfoOperation(_ name: String) {
        command(name) { lib, rig in
            guard let op = lib.rigVfoOp else { return -11 }
            let code = lib.vfoOp(name)
            return code == 0 ? -11 : op(rig, HamlibLibrary.vfoCurrent, code)
        }
    }

    func startTune() { vfoOperation("TUNE") }
    func exchangeReceivers() { vfoOperation("XCHG") }

    private func selectVFO(named name: String) {
        command("VFO " + name) { lib, rig in
            guard let set = lib.rigSetVfo else { return -11 }
            let vfo = lib.vfo(name)
            return vfo == 0 ? -11 : set(rig, vfo)
        }
    }

    // MARK: Satelity

    nonisolated private static func modeCode(_ lib: HamlibLibrary, _ mode: RigMode) -> UInt64 {
        let name: String
        switch mode {
        case .lsb: name = "LSB"
        case .usb: name = "USB"
        case .cwU: name = "CW"
        case .cwL: name = "CWR"
        case .am, .amN: name = "AM"
        case .fm, .fmN: name = "FM"
        case .rttyL: name = "RTTY"
        case .rttyU: name = "RTTYR"
        case .dataL: name = "PKTLSB"
        case .dataU: name = "PKTUSB"
        case .dataFM: name = "PKTFM"
        }
        return name.withCString { lib.rigParseMode($0) }
    }

    /// Split: rig_set_split_vfo (VFO B nadaje) i rig_set_split_mode; tryb satelitarny: funkcja SATMODE, tryby na Main / Sub.
    func satPrepare(_ layout: SatLayout, rxMode: RigMode?, txMode: RigMode?) {
        switch layout {
        case .split:
            if let rxMode { setMode(rxMode, hz: 0) }
            command(L("split VFO A/B")) { lib, rig in
                guard let set = lib.rigSetSplitVfo else { return -11 }
                return set(rig, HamlibLibrary.vfoCurrent, 1, lib.vfo("VFOB"))
            }
            if let txMode {
                command(L("tryb nadawania {1}", txMode.label)) { lib, rig in
                    guard let set = lib.rigSetSplitMode else { return -11 }
                    return set(rig, HamlibLibrary.vfoCurrent, HamlibDriver.modeCode(lib, txMode), HamlibLibrary.passbandNoChange)
                }
            }
        case .satMode:
            command(L("tryb satelitarny")) { lib, rig in
                guard let set = lib.rigSetFunc else { return -11 }
                let code = lib.function("SATMODE")
                return code == 0 ? -11 : set(rig, HamlibLibrary.vfoCurrent, code, 1)
            }
            for (vfoName, mode) in [("Main", txMode), ("Sub", rxMode)] {
                guard let mode else { continue }
                command(L("tryb {1} ({2})", mode.label, vfoName)) { lib, rig in
                    lib.rigSetMode(rig, lib.vfo(vfoName), HamlibDriver.modeCode(lib, mode), HamlibLibrary.passbandNoChange)
                }
            }
        case .rxOnly, .twoRadios:
            if let rxMode { setMode(rxMode, hz: 0) }
        }
    }

    func satUpdate(_ layout: SatLayout, rx: Int?, tx: Int?) {
        guard opened, pendingCommands < 4 else { return }          // radio nie nadąża - pomijamy tę sekundę
        command(L("Doppler"), log: false) { lib, rig in
            var rc: Int32 = 0
            switch layout {
            case .split:
                if let rx { rc = lib.rigSetFreq(rig, HamlibLibrary.vfoCurrent, Double(rx)) }
                if let tx, rc == 0 {
                    guard let set = lib.rigSetSplitFreq else { return -11 }
                    rc = set(rig, HamlibLibrary.vfoCurrent, Double(tx))
                }
            case .satMode:
                if let tx { rc = lib.rigSetFreq(rig, lib.vfo("Main"), Double(tx)) }
                if let rx, rc == 0 { rc = lib.rigSetFreq(rig, lib.vfo("Sub"), Double(rx)) }
            case .rxOnly, .twoRadios:
                if let rx { rc = lib.rigSetFreq(rig, HamlibLibrary.vfoCurrent, Double(rx)) }
            }
            return rc
        }
    }

    func satFinish(_ layout: SatLayout) {
        if layout == .split {
            command(L("split wyłączony")) { lib, rig in
                guard let set = lib.rigSetSplitVfo else { return -11 }
                return set(rig, HamlibLibrary.vfoCurrent, 0, lib.vfo("VFOA"))
            }
        } else if layout == .satMode {
            command(L("tryb satelitarny wyłączony")) { lib, rig in
                guard let set = lib.rigSetFunc else { return -11 }
                let code = lib.function("SATMODE")
                return code == 0 ? -11 : set(rig, HamlibLibrary.vfoCurrent, code, 0)
            }
        }
    }

    /// Przemiennik: rig_set_rptr_shift / rig_set_rptr_offs i ton z blokadą szumów (rig_set_ctcss_sql + funkcja TSQL).
    func setRepeater(shiftHz: Int, toneHz: Double?) {
        let shift: Int32 = shiftHz == 0 ? 0 : (shiftHz < 0 ? 1 : 2)
        let offset = abs(shiftHz)
        command(L("przesunięcie przemiennika")) { lib, rig in
            guard let setShift = lib.rigSetRptrShift else { return -11 }
            var rc = setShift(rig, HamlibLibrary.vfoCurrent, shift)
            if rc == 0, offset > 0, let setOffs = lib.rigSetRptrOffs { rc = setOffs(rig, HamlibLibrary.vfoCurrent, offset) }
            return rc
        }
        let tenths = UInt32(((toneHz ?? 0) * 10).rounded())
        command(toneHz.map { "TSQL " + String(format: "%.1f", $0) + " Hz" } ?? L("CTCSS wyłączony")) { lib, rig in
            if tenths > 0 {
                guard let setSql = lib.rigSetCtcssSql else { return -11 }
                _ = lib.rigSetCtcssTone?(rig, HamlibLibrary.vfoCurrent, tenths)
                let rc = setSql(rig, HamlibLibrary.vfoCurrent, tenths)
                if rc != 0 { return rc }
            }
            guard let set = lib.rigSetFunc else { return -11 }
            let tsql = lib.function("TSQL"), tone = lib.function("TONE")
            if tone != 0 { _ = set(rig, HamlibLibrary.vfoCurrent, tone, 0) }
            return tsql == 0 ? -11 : set(rig, HamlibLibrary.vfoCurrent, tsql, tenths > 0 ? 1 : 0)
        }
    }

    func setCTCSS(_ hz: Double?, layout: SatLayout) {
        let tenths = UInt32(((hz ?? 0) * 10).rounded())
        let label = hz.map { "CTCSS " + String(format: "%.1f", $0) + " Hz" } ?? L("CTCSS wyłączony")
        command(label) { lib, rig in
            let vfo = layout == .satMode ? lib.vfo("Main") : HamlibLibrary.vfoCurrent
            if tenths > 0 {
                guard let setTone = lib.rigSetCtcssTone else { return -11 }
                let rc = setTone(rig, vfo, tenths)
                if rc != 0 { return rc }
            }
            guard let set = lib.rigSetFunc else { return -11 }
            let code = lib.function("TONE")
            return code == 0 ? -11 : set(rig, vfo, code, tenths > 0 ? 1 : 0)
        }
    }

    func selectVFO(_ vfo: RigVFO) { selectVFO(named: vfo == .a ? "VFOA" : "VFOB") }
    func selectReceiver(main: Bool) { selectVFO(named: main ? "Main" : "Sub") }

    func sendRaw(_ command: String) {}
    var cwKeyer: RigCWKeyer { library?.rigSendMorse == nil ? .none : .text(limit: 50) }

    func sendMorse(_ text: String) {
        command("CW „" + text + "”") { lib, rig in
            guard let send = lib.rigSendMorse else { return -11 }
            return text.withCString { send(rig, HamlibLibrary.vfoCurrent, $0) }
        }
    }

    func setKeyerSpeed(_ wpm: Int) {
        let value = Int32(wpm)
        command(L("prędkość klucza {1} WPM", wpm)) { lib, rig in HamlibDriver.setLevel(lib, rig, "KEYSPD", int: value) }
    }

    func stopMorse() {
        command("stop CW") { lib, rig in
            guard let stop = lib.rigStopMorse else { return -11 }
            return stop(rig, HamlibLibrary.vfoCurrent)
        }
    }
}
