import Foundation
import Network

// MARK: - Tryb emisji

/// Tryb emisji radia. Wewnętrznie program używa kodów jak w Yaesu (komenda MD: "1" LSB, "2" USB, "3" CW-U…),
/// bo z nich korzysta dziennik (LogModePreset.forRadio), DX Cluster i POTA. Każdy sterownik tłumaczy je
/// na swój protokół i z powrotem.
enum RigMode: String, CaseIterable, Identifiable {
    case lsb = "1", usb = "2", cwU = "3", fm = "4", am = "5", rttyL = "6", cwL = "7", dataL = "8", rttyU = "9"
    case dataFM = "A", fmN = "B", dataU = "C", amN = "D"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .lsb: return "LSB"
        case .usb: return "USB"
        case .cwU: return "CW"
        case .cwL: return "CW-R"
        case .fm: return "FM"
        case .fmN: return "FM-N"
        case .am: return "AM"
        case .amN: return "AM-N"
        case .rttyL: return "RTTY"
        case .rttyU: return "RTTY-R"
        case .dataL: return "DATA-L"
        case .dataU: return "DATA-U"
        case .dataFM: return "DATA-FM"
        }
    }

    /// Tryby w przełączniku na pasku radia.
    static let selectable: [RigMode] = [.lsb, .usb, .cwU, .cwL, .am, .fm, .rttyL, .dataL, .dataU, .dataFM]

    /// Fonia dla częstotliwości: LSB poniżej 10 MHz, USB powyżej (także 6 m – 23 cm).
    static func ssb(for hz: Int) -> RigMode { hz < 10_000_000 ? .lsb : .usb }
}

/// VFO radia.
enum RigVFO: String, CaseIterable, Identifiable {
    case a = "A", b = "B"
    var id: String { rawValue }
}

// MARK: - Profil radia

/// Rodzaj protokołu sterowania.
enum RigProtocol: String, Codable, CaseIterable, Identifiable {
    case yaesu, yaesuBinary, kenwood, elecraft, icom, hamlib, rigctld
    var id: String { rawValue }

    var name: String {
        switch self {
        case .yaesu: return L("Yaesu (CAT tekstowy)")
        case .yaesuBinary: return L("Yaesu FT-817/857/897 (CAT binarny)")
        case .kenwood: return "Kenwood"
        case .elecraft: return "Elecraft"
        case .icom: return "Icom CI-V"
        case .hamlib: return L("Hamlib wbudowany (300+ radiostacji)")
        case .rigctld: return L("Hamlib rigctld / CAT2RIG (sieć)")
        }
    }

    var usesSerial: Bool { self != .rigctld }
}

/// Zapisane radio: protokół, port i prędkość (albo adres rigctld), adres CI-V, zakres pracy.
struct RigProfile: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var model: String
    var proto: RigProtocol
    var port = ""
    var baud = 38400
    /// Icom: adres radia na szynie CI-V (np. 0x94 – IC-7300).
    var civAddress = 0x94
    /// Kenwood TS-590/890/990 i Icom: tryby DATA przez osobną komendę (DA / 1A 06).
    var dataCommand = true
    /// Linie DTR i RTS po otwarciu portu: wyłączone (bezpiecznie – w wielu radiach RTS/DTR kluczuje nadajnik)
    /// albo włączone (interfejsy CI-V zasilane z linii portu).
    var serialLinesOn = false
    var host = "127.0.0.1"
    var tcpPort = 4532
    /// Najwyższa częstotliwość radia (Hz) - strojenie spoza zakresu jest pomijane.
    var maxHz = 470_000_000
    var minHz = 30_000
    /// Moc maksymalna radia w W (przeliczanie mocy i miernika PO; nil w profilach sprzed tej wersji = 100 W).
    var maxPowerW: Int?

    var ratedPower: Int { max(maxPowerW ?? 100, 1) }
    /// Radio z dwoma odbiornikami (Main/Sub, np. IC-9700: 2 m / 70 cm). nil w starszych profilach - wg modelu.
    var dualReceiver: Bool?

    var hasSubReceiver: Bool {
        dualReceiver ?? RigPreset.dualReceiverModels.contains { model.contains($0) }
    }

    // Ustawienia portu i protokołu (wg CAT2RIG). nil - wartość domyślna dla modelu.
    var stopBitsSetting: Int?
    var rtsCtsSetting: Bool?
    var freqDigitsSetting: Int?
    var catPTTSetting: Bool?
    var powerMeterSetting: Bool?
    /// Wbudowany Hamlib: numer modelu (`rigctl -l`).
    var hamlibModel: Int?
    /// Urządzenia audio tego radia z wersji do 1.1.0 - tylko odczyt przy przejściu na `RigAudioMemory`.
    var audioInUID: String?
    var audioOutUID: String?
    /// PTT linią portu szeregowego: "DTR" albo "RTS"; nil / pusty - PTT komendą CAT.
    var pttLine: String?
    /// Port linii PTT (np. interfejs Digirig / SignaLink / drugi port radia); nil / pusty - port CAT radia.
    var pttPort: String?

    var usesLinePTT: Bool { !(pttLine ?? "").isEmpty }
    var linePTTPort: String { (pttPort ?? "").isEmpty ? port : pttPort! }

    /// Hamlib: adres CI-V przekazujemy tylko dla Icom/Xiegu (inne modele go nie mają).
    var hamlibCivAddress: Bool {
        guard proto == .hamlib, let id = hamlibModel else { return false }
        return (3000..<4000).contains(id)                       // backend Icom w Hamlib: 3xxx (także Xiegu)
    }

    /// Bity stopu: starsze i nowsze Yaesu - 2 (działa też, gdy radio używa 1), pozostałe - 1.
    var stopBits: Int { stopBitsSetting ?? (proto == .yaesu || proto == .yaesuBinary ? 2 : 1) }
    /// Sprzętowa kontrola przepływu RTS/CTS (Yaesu z włączonym „CAT RTS” w menu radia).
    var rtsCts: Bool { rtsCtsSetting ?? false }
    /// Liczba cyfr częstotliwości w komendzie FA: Yaesu 9 albo 8 (FTDX5000/3000/1200, FT-2000, FT-950, FT-450).
    var freqDigits: Int {
        if let freqDigitsSetting { return freqDigitsSetting }
        switch proto {
        case .yaesu: return RigPreset.yaesu8DigitModels.contains { model.contains($0) } ? 8 : 9
        default: return 11
        }
    }
    /// PTT komendą CAT (nie mają go m.in. IC-706MKIIG, IC-718, IC-746PRO, IC-756PROIII, Xiegu X108G).
    var catPTT: Bool { catPTTSetting ?? !RigPreset.noCatPTTModels.contains { model.contains($0) } }
    /// Icom: miernik mocy 15 11 (nowsze modele - te same, które mają tryb DATA 1A 06).
    var powerMeter: Bool { powerMeterSetting ?? (proto != .icom || dataCommand) }

    func covers(_ hz: Int) -> Bool { (minHz...maxHz).contains(hz) }

    /// Radio ma tryb DATA (DATA-U / USB-D / PKT). Bez niego (np. IC-706MKIIG, TS-480, FT-817/857/897) emisje
    /// cyfrowe (FT8, PSK, pomiar SWR z tonem) idą w zwykłym USB - dźwięk z wejścia ACC/DATA radia.
    /// Modele bez trybu DATA rozpoznawane po nazwie - niezależnie od sterownika (także Hamlib / rigctld) i adresu
    /// CI-V (np. profil IC-706MKIIG ze zmienionym adresem albo przez Hamlib dostawał DATA-U).
    static let noDataModels = ["IC-706", "IC-718", "IC-746PRO", "IC-910H", "FT-817", "FT-818", "FT-857", "FT-897",
                               "FT-450", "FT-840", "FT-1000", "TS-480", "TS-50", "TS-570", "X108", "X5105"]

    var hasDataMode: Bool {
        if Self.noDataModels.contains(where: { model.uppercased().contains($0.uppercased()) || name.uppercased().contains($0.uppercased()) }) {
            return false
        }
        switch proto {
        case .icom:
            // radia bez trybu DATA po adresie CI-V - także w profilach utworzonych przed dodaniem tej opcji:
            // IC-706 (48), IC-706MKII (4E), IC-706MKIIG (58), IC-718 (5E), IC-746PRO (66), IC-910H (60)
            if [0x48, 0x4E, 0x58, 0x5E, 0x66, 0x60].contains(civAddress) { return false }
            return dataCommand
        case .kenwood, .elecraft: return dataCommand
        case .yaesuBinary: return false
        default: return true
        }
    }

    /// Pasma obsługiwane w trybie kilku radiostacji (np. FT-710: 160 m – 4 m, IC-706: 2 m i 70 cm).
    /// nil albo pusta lista - wszystkie pasma z zakresu radia.
    var bands: [String]?

    /// Czy radio ma pracować na tym paśmie (lista pasm wybrana przez użytkownika, inaczej zakres radia).
    func handles(_ hz: Int) -> Bool {
        guard covers(hz) else { return false }
        guard let bands, !bands.isEmpty else { return true }
        guard let band = Bands.name(for: hz) else { return false }
        return bands.contains(band)
    }

    /// Skop RF przez CI-V (komenda 27): IC-7300 (94), IC-7300MK2 (B6), IC-7610 (98), IC-705 (A4), IC-9700 (A2),
    /// IC-905 (AC), IC-7851 (8E) - tylko protokół Icom CI-V (przez Hamlib danych widma nie ma).
    var hasCIVScope: Bool {
        guard proto == .icom else { return false }
        if [0x94, 0xB6, 0x98, 0xA4, 0xA2, 0xAC, 0x8E].contains(civAddress) { return true }
        return ["7300", "7610", "705", "9700", "905", "7851"].contains { model.contains($0) }
    }

    /// FT-710: skop RF przez wbudowany mostek USB FT4222 (osobno od portu CAT).
    var hasFT4222Scope: Bool {
        let m = model.uppercased()
        return m.contains("FT-710") || m.contains("FT710")
    }

    /// Pasma wybrane ręcznie (do wyboru radia - ma pierwszeństwo przed radiem „wszystkie pasma”).
    var hasBandList: Bool { !(bands ?? []).isEmpty }

    /// Opis zakresu, np. „HF–70 cm”.
    var rangeLabel: String {
        if minHz >= 144_000_000 { return maxHz > 1_300_000_000 ? "2 m – 3 cm" : "2 m – 23 cm" }
        switch maxHz {
        case ..<56_000_000: return "HF + 6 m"
        case ..<72_000_000: return "HF + 6 m + 4 m"
        case ..<150_000_000: return "HF – 2 m"
        case ..<500_000_000: return "HF – 70 cm"
        default: return "HF – 23 cm"
        }
    }
}

/// Gotowe ustawienia popularnych radiostacji (do wyboru przy dodawaniu radia; wszystko można zmienić).
struct RigPreset: Identifiable {
    let model: String
    let proto: RigProtocol
    let baud: Int
    var civ = 0
    var dataCommand = true
    var minHz = 30_000
    var maxHz: Int
    var note = ""
    /// Sprawdzone na prawdziwym radiu (CAT2RIG albo QSO Studio).
    var verified = false
    var id: String { model }

    static let hf6 = 56_000_000, hf4 = 72_000_000, to2m = 148_000_000, to70 = 450_000_000, to23 = 1_300_000_000

    static let all: [RigPreset] = [
        // Yaesu - nowy CAT tekstowy (FA/MD0)
        RigPreset(model: "Yaesu FT-710", proto: .yaesu, baud: 38400, maxHz: hf4, verified: true),
        // FTX-1: CAT jak FTDX101 (MD0/MD1, MAIN/SUB, RM4-6), port Enhanced (CAT-1) 38400. Jedno radio: Field
        // (głowica 10 W) albo Optima (głowica + SPA-1: 100 W i skrzynka antenowa) - program rozpoznaje SPA-1
        // po odpowiedzi PC (PC1… głowica, PC2… SPA-1).
        RigPreset(model: "Yaesu FTX-1", proto: .yaesu, baud: 38400, maxHz: to70,
                  note: L("Field i Optima (SPA-1) - wzmacniacz i tuner rozpoznawane samoczynnie. Port CAT-1 (Enhanced COM, pierwszy z dwóch portów USB), 38400 bps; firmware MAIN 1.08 lub nowszy")),
        RigPreset(model: "Yaesu FTDX10", proto: .yaesu, baud: 38400, maxHz: hf4),
        RigPreset(model: "Yaesu FTDX101D / MP", proto: .yaesu, baud: 38400, maxHz: hf4),
        RigPreset(model: "Yaesu FT-991 / FT-991A", proto: .yaesu, baud: 38400, maxHz: to70),
        RigPreset(model: "Yaesu FT-891", proto: .yaesu, baud: 38400, maxHz: hf6),
        RigPreset(model: "Yaesu FTDX3000 / FTDX5000", proto: .yaesu, baud: 38400, maxHz: hf6),
        RigPreset(model: "Yaesu FTDX1200", proto: .yaesu, baud: 38400, maxHz: hf6),
        RigPreset(model: "Yaesu FT-2000", proto: .yaesu, baud: 38400, maxHz: hf6),
        RigPreset(model: "Yaesu FT-950", proto: .yaesu, baud: 38400, maxHz: hf6),
        RigPreset(model: "Yaesu FT-450D", proto: .yaesu, baud: 38400, maxHz: hf6),
        // Yaesu - starszy CAT binarny
        RigPreset(model: "Yaesu FT-817 / FT-818", proto: .yaesuBinary, baud: 4800, maxHz: to70),
        RigPreset(model: "Yaesu FT-857 / FT-857D", proto: .yaesuBinary, baud: 4800, maxHz: to70),
        RigPreset(model: "Yaesu FT-897 / FT-897D", proto: .yaesuBinary, baud: 4800, maxHz: to70),
        // Kenwood
        RigPreset(model: "Kenwood TS-590S / SG", proto: .kenwood, baud: 115200, maxHz: hf6),
        RigPreset(model: "Kenwood TS-890S", proto: .kenwood, baud: 115200, maxHz: hf4),
        RigPreset(model: "Kenwood TS-990S", proto: .kenwood, baud: 115200, maxHz: hf6),
        RigPreset(model: "Kenwood TS-480", proto: .kenwood, baud: 57600, dataCommand: false, maxHz: hf6),
        RigPreset(model: "Kenwood TS-2000", proto: .kenwood, baud: 57600, dataCommand: false, maxHz: to23,
                  note: L("23 cm tylko z modułem UT-20")),
        // Elecraft
        RigPreset(model: "Elecraft K3 / K3S", proto: .elecraft, baud: 38400, dataCommand: false, maxHz: hf6),
        RigPreset(model: "Elecraft K4", proto: .elecraft, baud: 115200, dataCommand: false, maxHz: hf6),
        RigPreset(model: "Elecraft KX3 / KX2", proto: .elecraft, baud: 38400, dataCommand: false, maxHz: hf6),
        RigPreset(model: "Elecraft K2", proto: .elecraft, baud: 4800, dataCommand: false, maxHz: 30_000_000),
        // Protokół Kenwood (emulacja TS-480)
        RigPreset(model: "QRP Labs QDX / QCX / QMX", proto: .kenwood, baud: 9600, dataCommand: false, maxHz: hf6),
        RigPreset(model: "DL2MAN (tr)uSDX", proto: .kenwood, baud: 38400, dataCommand: false, maxHz: 30_000_000),
        // Icom CI-V
        RigPreset(model: "Icom IC-7300", proto: .icom, baud: 115200, civ: 0x94, maxHz: hf4),
        RigPreset(model: "Icom IC-7300MK2", proto: .icom, baud: 115200, civ: 0xB6, maxHz: hf4),
        RigPreset(model: "Icom IC-7610", proto: .icom, baud: 115200, civ: 0x98, maxHz: hf6),
        RigPreset(model: "Icom IC-705", proto: .icom, baud: 115200, civ: 0xA4, maxHz: to70),
        RigPreset(model: "Icom IC-9700", proto: .icom, baud: 115200, civ: 0xA2, minHz: 144_000_000, maxHz: to23,
                  verified: true),
        RigPreset(model: "Icom IC-905", proto: .icom, baud: 115200, civ: 0xAC, minHz: 144_000_000, maxHz: 10_500_000_000,
                  note: L("pasma powyżej 23 cm - tylko zapis w dzienniku")),
        RigPreset(model: "Icom IC-7100", proto: .icom, baud: 19200, civ: 0x88, maxHz: to70),
        RigPreset(model: "Icom IC-9100", proto: .icom, baud: 19200, civ: 0x7C, maxHz: to23, note: L("23 cm z modułem UX-9100")),
        RigPreset(model: "Icom IC-7851", proto: .icom, baud: 115200, civ: 0x8E, maxHz: hf6),
        RigPreset(model: "Icom IC-7600", proto: .icom, baud: 19200, civ: 0x7A, maxHz: hf6),
        RigPreset(model: "Icom IC-910H", proto: .icom, baud: 19200, civ: 0x60, dataCommand: false, minHz: 144_000_000, maxHz: to23),
        RigPreset(model: "Icom IC-7000", proto: .icom, baud: 19200, civ: 0x70, dataCommand: false, maxHz: to70),
        RigPreset(model: "Icom IC-706MKIIG", proto: .icom, baud: 19200, civ: 0x58, dataCommand: false, maxHz: to70,
                  note: L("bez PTT przez CI-V - PTT linią RTS/DTR albo z mikrofonu"), verified: true),
        RigPreset(model: "Icom IC-7200", proto: .icom, baud: 19200, civ: 0x76, dataCommand: false, maxHz: hf6),
        RigPreset(model: "Icom IC-7410", proto: .icom, baud: 19200, civ: 0x80, dataCommand: false, maxHz: hf6),
        RigPreset(model: "Icom IC-746PRO", proto: .icom, baud: 19200, civ: 0x66, dataCommand: false, maxHz: to2m,
                  note: L("bez PTT przez CI-V - PTT linią RTS/DTR albo z mikrofonu")),
        RigPreset(model: "Icom IC-756PROIII", proto: .icom, baud: 19200, civ: 0x6E, dataCommand: false, maxHz: hf6,
                  note: L("bez PTT przez CI-V - PTT linią RTS/DTR albo z mikrofonu")),
        RigPreset(model: "Icom IC-718", proto: .icom, baud: 9600, civ: 0x5E, dataCommand: false, maxHz: 30_000_000,
                  note: L("bez PTT przez CI-V - PTT linią RTS/DTR albo z mikrofonu")),
        // Xiegu (CI-V zgodne z Icom)
        RigPreset(model: "Xiegu G90", proto: .icom, baud: 19200, civ: 0x88, dataCommand: false, maxHz: 30_000_000),
        RigPreset(model: "Xiegu X6100", proto: .icom, baud: 19200, civ: 0x70, dataCommand: false, maxHz: hf6),
        RigPreset(model: "Xiegu X5105", proto: .icom, baud: 19200, civ: 0x70, dataCommand: false, maxHz: hf6),
        RigPreset(model: "Xiegu X108G", proto: .icom, baud: 19200, civ: 0x70, dataCommand: false, maxHz: 30_000_000,
                  note: L("bez PTT przez CI-V - PTT linią RTS/DTR albo z mikrofonu")),
        // Wszystko inne
        RigPreset(model: L("Dowolne radio przez wbudowany Hamlib"), proto: .hamlib, baud: 38400, maxHz: 10_500_000_000,
                  note: L("ponad 300 modeli bez osobnego programu - wybierz model z listy Hamlib i port")),
        RigPreset(model: L("Inne radio przez Hamlib (rigctld)"), proto: .rigctld, baud: 0, maxHz: 10_500_000_000,
                  note: L("np. FT-847, Flex, SDR - uruchom rigctld z modelem swojego radia albo CAT2RIG (wspólne radio z WSJT-X)"))
    ]

    /// Yaesu z 8-cyfrową częstotliwością w FA (wg CAT2RIG / Hamlib).
    static let yaesu8DigitModels = ["FTDX5000", "FTDX3000", "FTDX1200", "FT-2000", "FT-950", "FT-450"]
    /// Radiostacje bez PTT komendą CAT.
    static let noCatPTTModels = ["IC-706", "IC-718", "IC-746PRO", "IC-756PRO", "X108G"]

    /// Radiostacje z dwoma odbiornikami (Main/Sub).
    static let dualReceiverModels = ["IC-9700", "IC-9100", "IC-910H", "IC-7610", "IC-7851", "FTDX101", "FTX-1", "TS-990"]

    /// Radiostacje o mocy innej niż 100 W.
    static let ratedPowers: [String: Int] = [
        "FTDX101D / MP": 200, "FTDX5000": 200, "TS-990": 200, "IC-7851": 200,
        "IC-705": 10, "IC-905": 10, "FTX-1 Field": 10, "KX3": 15, "K4": 100, "K2": 15,
        "FT-817": 5, "G90": 20, "X6100": 10, "X5105": 5, "X108G": 20, "QDX": 5, "uSDX": 5
    ]

    func makeProfile() -> RigProfile {
        var profile = RigProfile(name: model, model: model, proto: proto)
        profile.baud = baud > 0 ? baud : 38400
        profile.civAddress = civ > 0 ? civ : 0x94
        profile.dataCommand = dataCommand
        profile.minHz = minHz
        profile.maxHz = maxHz
        profile.maxPowerW = Self.ratedPowers.first { model.contains($0.key) }?.value ?? 100
        return profile
    }
}

// MARK: - Sterowniki

/// Odczyt z radia przekazywany do RigController (pola nil - bez zmiany).
struct RigReading {
    var freqHz: Int?
    var mode: RigMode?
    var info: String?
    /// Nadawanie zgłoszone przez radio (nil - radio tego nie podaje w odpytywaniu).
    var transmitting: Bool?
    /// Mierniki podczas nadawania (już przeliczone): SWR i moc wyjściowa w W, z surowym odczytem do komunikatów.
    var swr: Double?
    var watts: Double?
    /// ALC podczas nadawania: 0…1 skali miernika ALC radia (1 = koniec skali / strefy ALC).
    var alc: Double?
    var raw: String?
    /// S-metr podczas odbioru: dB względem S9 (S9 = 0, S1 = -48, S9+60 = 60).
    var signalDB: Double?
    /// Ustawienia odczytywane co kilka sekund: moc nadajnika (W) i tuner antenowy.
    var powerSetting: Int?
    var tunerOn: Bool?
    /// Filtr odbioru w radiu: numer szerokości (SH) i przesunięcie w Hz (IS) - `RigFilter`.
    var filterCode: Int?
    var ifShift: Int?
}

/// Jak radio nadaje tekst CW własnym kluczem (bez linii DTR/RTS).
enum RigCWKeyer {
    case none              // brak - tylko linia DTR/RTS
    case ft710Memory       // FT-710: pamięć klucza KM5 + KY05 (tryb sprawdzony przy radiu)
    case text(limit: Int)  // tekst wprost: Kenwood/Elecraft KY, Icom 17, Hamlib send_morse
}

/// Wspólny interfejs sterowników. Wszystkie wywołania i wywołania zwrotne - na głównym wątku.
@MainActor
protocol RigDriver: AnyObject {
    var onReading: ((RigReading) -> Void)? { get set }
    var onLog: ((String) -> Void)? { get set }
    var onFailure: ((String) -> Void)? { get set }
    func open() throws
    func close()
    /// Odpytanie: zawsze częstotliwość i tryb; `meters` - mierniki SWR/PO (podczas nadawania);
    /// `slow` - co kilka sekund moc nadajnika i tuner.
    func poll(meters: Bool, slow: Bool)
    func setPower(_ watts: Int)
    func setTuner(_ on: Bool)
    /// Radio podaje moc wyjściową podczas nadawania (miernik PO).
    var hasPowerMeter: Bool { get }
    /// VFO A/B, odbiornik główny/pomocniczy (Main/Sub) i strojenie tunera antenowego.
    func selectVFO(_ vfo: RigVFO)
    func selectReceiver(main: Bool)
    /// Zamiana odbiorników MAIN ⇄ SUB (IC-9700: nadaje tylko MAIN - pasmo z dołu przechodzi na górę).
    func exchangeReceivers()
    func startTune()
    func setFrequency(_ hz: Int)
    func setMode(_ mode: RigMode, hz: Int)
    /// Szeroki filtr odbioru (3000 Hz) w DATA-U - FT8/FT4 potrzebują całego pasma audio.
    func setWideDataFilter()
    /// WIDTH (numer z `RigFilter`) i SHIFT w Hz; nil - bez zmiany.
    func setFilter(code: Int?, shift: Int?)
    /// Nadawanie (PTT przez CAT). Sterownik ustawia też komendę zwolnienia przy zamykaniu programu.
    func ptt(_ on: Bool)
    /// Surowa komenda tekstowa (Yaesu/Kenwood/Elecraft) - odpowiedzi przychodzą przez onToken.
    func sendRaw(_ command: String)
    var onToken: ((String) -> Void)? { get set }
    /// Klucz CW radia: obsługa, nadanie kawałka tekstu, prędkość, zatrzymanie.
    var cwKeyer: RigCWKeyer { get }
    func sendMorse(_ text: String)
    func setKeyerSpeed(_ wpm: Int)
    func stopMorse()

    // Praca przez satelity (poprawka Dopplera przez CAT)
    /// Przygotowanie układu: split VFO A/B albo tryb satelitarny MAIN/SUB, tryby odbioru i nadawania.
    func satPrepare(_ layout: SatLayout, rxMode: RigMode?, txMode: RigMode?)
    /// Jedna aktualizacja: odbiór (VFO A / SUB) i nadawanie (VFO B / MAIN) w jednej, uporządkowanej sekwencji.
    func satUpdate(_ layout: SatLayout, rx: Int?, tx: Int?)
    /// Koniec pracy: split / tryb satelitarny wyłączone.
    func satFinish(_ layout: SatLayout)
    /// Ton CTCSS na nadawaniu (nil - wyłączony).
    func setCTCSS(_ hz: Double?, layout: SatLayout)
    /// Ustawienie nadawania wymaga przełączenia VFO / odbiornika w radiu (widać to na wyświetlaczu) -
    /// nadawanie poprawiamy wtedy rzadziej.
    func satTXSwitchesVFO(_ layout: SatLayout) -> Bool
    /// Przemiennik: duplex (DUP− / DUP+ z przesunięciem, 0 - simpleks) i ton z blokadą szumów TSQL (nil - bez tonu).
    func setRepeater(shiftHz: Int, toneHz: Double?)
}

/// Układ pracy przez satelitę.
enum SatLayout: String, CaseIterable, Identifiable, Codable {
    /// Tylko odbiór z poprawką Dopplera (nadawanie - bez zmian).
    case rxOnly
    /// Half-duplex: odbiór na VFO A, nadawanie na VFO B (split) - także między pasmami (np. IC-706MKIIG, FT-817).
    case split
    /// Full duplex w jednym radiu: tryb satelitarny, MAIN - nadawanie, SUB - odbiór (IC-9700, IC-910H, TS-2000…).
    case satMode
    /// Dwa radia: aktywne odbiera, drugie (połączone w tle) nadaje.
    case twoRadios
    var id: String { rawValue }

    var name: String {
        switch self {
        case .rxOnly: return L("Tylko odbiór")
        case .split: return L("Half-duplex: split VFO A/B")
        case .satMode: return L("Full duplex: tryb satelitarny MAIN/SUB")
        case .twoRadios: return L("Dwa radia: odbiór + nadawanie")
        }
    }
}

/// Standardowe tony CTCSS (Hz) - kolejność jak w radiach Yaesu (numery 000-049).
enum CTCSS {
    static let tones: [Double] = [67.0, 69.3, 71.9, 74.4, 77.0, 79.7, 82.5, 85.4, 88.5, 91.5, 94.8, 97.4, 100.0, 103.5,
                                  107.2, 110.9, 114.8, 118.8, 123.0, 127.3, 131.8, 136.5, 141.3, 146.2, 151.4, 156.7,
                                  159.8, 162.2, 165.5, 167.9, 171.3, 173.8, 177.3, 179.9, 183.5, 186.2, 189.9, 192.8,
                                  196.6, 199.5, 203.5, 206.5, 210.7, 218.1, 225.7, 229.1, 233.6, 241.8, 250.3, 254.1]
    /// Lista 42 tonów Kenwood (TS-2000, TS-590 - numery 01-42, za Hamlib).
    static let kenwood: [Double] = [67.0, 69.3, 71.9, 74.4, 77.0, 79.7, 82.5, 85.4, 88.5, 91.5, 94.8, 97.4, 100.0, 103.5,
                                    107.2, 110.9, 114.8, 118.8, 123.0, 127.3, 131.8, 136.5, 141.3, 146.2, 151.4, 156.7,
                                    162.2, 167.9, 173.8, 179.9, 186.2, 192.8, 203.5, 206.5, 210.7, 218.1, 225.7, 229.1,
                                    233.6, 241.8, 250.3, 254.1]
    static func index(_ hz: Double, in list: [Double]) -> Int? { list.firstIndex { abs($0 - hz) < 0.05 } }
    /// 67.0 -> [0x00, 0x06, 0x70] (Icom 1B 00) i [0x06, 0x70] (Yaesu binarny).
    static func bcd(_ hz: Double) -> [UInt8] {
        let v = Int((hz * 10).rounded())
        return [UInt8((v / 1000) << 4 | (v / 100 % 10)), UInt8((v / 10 % 10) << 4 | v % 10)]
    }
}

/// Domyślnie: tylko odbiór (radio bez obsługi splitu przez CAT).
extension RigDriver {
    func setFilter(code: Int?, shift: Int?) {}
    func setWideDataFilter() {}                                // inne radia: szerokość filtra bez zmian
    func satPrepare(_ layout: SatLayout, rxMode: RigMode?, txMode: RigMode?) {
        if let rxMode { setMode(rxMode, hz: 0) }
        if layout == .split || layout == .satMode {
            onLog?(L("! To radio nie ma splitu / trybu satelitarnego przez CAT w QSO Studio - nadawanie ustaw ręcznie"))
        }
    }
    func satUpdate(_ layout: SatLayout, rx: Int?, tx: Int?) {
        if let rx { setFrequency(rx) }
    }
    func satFinish(_ layout: SatLayout) {}
    func satTXSwitchesVFO(_ layout: SatLayout) -> Bool { false }
    func setRepeater(shiftHz: Int, toneHz: Double?) {
        if shiftHz != 0 || toneHz != nil {
            onLog?(L("! Duplex i ton przemiennika przez CAT niedostępne w tym radiu - ustaw je w radiu"))
        }
    }
    func setCTCSS(_ hz: Double?, layout: SatLayout) {
        if hz != nil { onLog?(L("! Ton CTCSS przez CAT niedostępny w tym radiu - włącz go w radiu")) }
    }
}

// MARK: Port szeregowy - wspólna podstawa

@MainActor
class SerialRigDriver {
    let profile: RigProfile
    let port = SerialPort()
    var onReading: ((RigReading) -> Void)?
    var onLog: ((String) -> Void)?
    var onFailure: ((String) -> Void)?
    var onToken: ((String) -> Void)?
    /// Pierwsze odpowiedzi radia po połączeniu trafiają do dziennika CAT (diagnostyka „radio nie odpowiada”).
    var loggedReplies = 0
    static let replyLogLimit = 30

    init(profile: RigProfile) {
        self.profile = profile
        port.onData = { [weak self] data in
            Task { @MainActor [weak self] in self?.received(data) }
        }
    }

    func open() throws {
        try port.open(path: profile.port, baud: profile.baud, stopBits: profile.stopBits, rtsCts: profile.rtsCts)
        // przy RTS/CTS linią RTS steruje sterownik portu (sprzętowa kontrola przepływu)
        if !profile.rtsCts { port.setControlLines(on: profile.serialLinesOn) }
        start()
    }

    func close() { port.close() }

    /// Pierwsze komendy po otwarciu portu.
    func start() {}
    func received(_ data: Data) {}

    func sendText(_ text: String, quiet: Bool = true) {
        port.write(text)
        if !quiet { onLog?("→ " + text) }
    }

    func sendRaw(_ command: String) { sendText(command, quiet: false) }
}

/// Protokoły tekstowe zakończone średnikiem (Yaesu, Kenwood, Elecraft).
@MainActor
class SemicolonRigDriver: SerialRigDriver {
    private var buffer = ""

    override func received(_ data: Data) {
        buffer += String(decoding: data, as: UTF8.self)
        while let index = buffer.firstIndex(of: ";") {
            let token = String(buffer[..<index]).trimmingCharacters(in: .whitespacesAndNewlines)
            buffer.removeSubrange(...index)
            if !token.isEmpty {
                if loggedReplies < Self.replyLogLimit { loggedReplies += 1; onLog?("← " + token + ";") }
                onToken?(token)
                parse(token)
            }
        }
        if buffer.count > 512 { buffer = "" }
    }

    func parse(_ token: String) {}
}

// MARK: Yaesu (FT-710, FT-991A, FTDX10, FTDX101, FT-891…)

@MainActor
final class YaesuDriver: SemicolonRigDriver, RigDriver {
    override func start() {
        port.sendOnTerminate = "TX0;"                     // zamknięcie programu zawsze kończy nadawanie
        sendText("AI0;ID;", quiet: false)
    }

    func poll(meters: Bool, slow: Bool) {
        sendText("FA;MD0;TX;" + (meters ? "RM4;RM5;RM6;" : "SM0;") + (slow ? "PC;AC;" : "")    // RM4 - ALC
                 + (meters ? "" : filterQuery()))
    }

    // MARK: WIDTH i SHIFT (FT-710)

    private var isFT710: Bool { profile.model.contains("FT-710") }
    private var mode: RigMode? { didSet { if mode != oldValue { filterCycle = 0; filterUnanswered = 0; filterRefused = false } } }
    private var filterCycle = 0
    private var filterUnanswered = 0
    private var filterRefused = false

    /// Odczyt gałek WIDTH i SHIFT co czwarte odpytanie (1 s). W AM i FM szerokość jest stała, więc nie pytamy,
    /// a gdy radio odrzuca pytanie - przestajemy do zmiany trybu.
    private func filterQuery() -> String {
        guard isFT710, !filterRefused, let mode, RigFilter.widths(mode) != nil else { return "" }
        defer { filterCycle += 1 }
        guard filterCycle % 4 == 0 else { return "" }
        filterUnanswered += 1
        return "SH0;IS0;"
    }

    func setFilter(code: Int?, shift: Int?) {
        guard isFT710 else { return }
        let command = (code.map(RigFilter.widthCommand) ?? "") + (shift.map(RigFilter.shiftCommand) ?? "")
        if !command.isEmpty { sendText(command, quiet: false) }
    }

    var hasPowerMeter: Bool { true }

    func ptt(_ on: Bool) { sendText(on ? "TX1;" : "TX0;", quiet: false) }
    /// FTX-1: PC z numerem urządzenia - 1 głowica Field (do 10 W), 2 wzmacniacz SPA-1 (do 100 W).
    private var isFTX1: Bool { profile.model.contains("FTX-1") }
    /// FTX-1 z SPA-1 (Optima)? Z odpowiedzi PC; nil - jeszcze nie wiadomo (wtedy wg profilu: stare profile
    /// „FTX-1 Field (10 W)” - głowica, pozostałe - SPA-1).
    private var ftx1HasAmp: Bool?
    private var ftx1Amp: Bool { ftx1HasAmp ?? !profile.model.contains("Field") }

    func setPower(_ watts: Int) {
        if isFTX1 {
            let maxW = ftx1Amp ? 100 : 10
            let w = min(max(watts, ftx1Amp ? 5 : 1), maxW)
            sendText(String(format: "PC%ld%03ld;", ftx1Amp ? 2 : 1, w), quiet: false)
        } else {
            sendText(String(format: "PC%03ld;", min(max(watts, 5), profile.ratedPower)), quiet: false)
        }
    }
    func setTuner(_ on: Bool) {
        if isFTX1, !ftx1Amp { onLog?(L("FTX-1 Field nie ma skrzynki antenowej - tuner jest we wzmacniaczu SPA-1 (Optima)")); return }
        sendText(on ? "AC001;" : "AC000;", quiet: false)
    }
    func startTune() {
        if isFTX1, !ftx1Amp { onLog?(L("FTX-1 Field nie ma skrzynki antenowej - tuner jest we wzmacniaczu SPA-1 (Optima)")); return }
        sendText("AC002;", quiet: false)
    }
    func selectVFO(_ vfo: RigVFO) { sendText(vfo == .a ? "VS0;" : "VS1;", quiet: false) }
    /// FTDX101: odbiornik główny/pomocniczy to też VS0/VS1.
    func selectReceiver(main: Bool) { selectVFO(main ? .a : .b) }
    /// FTDX101: zamiana VFO głównego z pomocniczym.
    func exchangeReceivers() { sendText("SV;", quiet: false) }

    var cwKeyer: RigCWKeyer { profile.model.contains("FT-710") ? .ft710Memory : .none }
    func sendMorse(_ text: String) {}
    func setKeyerSpeed(_ wpm: Int) { sendText(String(format: "KS%03ld;", min(max(wpm, 4), 60)), quiet: false) }
    func stopMorse() { sendText("KY00;", quiet: false) }

    /// FA z 9 cyframi (FT-710, FT-991…) albo 8 (FTDX3000/5000/1200, FT-2000, FT-950, FT-450).
    func setFrequency(_ hz: Int) {
        let digits = profile.freqDigits
        let limit = digits >= 9 ? 999_999_999 : 99_999_999
        let value = String(min(hz, limit))
        sendText("FA" + String(repeating: "0", count: max(0, digits - value.count)) + value + ";", quiet: false)
    }

    func setMode(_ mode: RigMode, hz: Int) { sendText("MD0\(mode.rawValue);", quiet: false) }

    /// FT-710: 3000 Hz w DATA (`RigFilter.wideDataCode`). Radio pamięta szerokość,
    /// więc po innym programie (np. Maclink przez Hamlib) zostawało ok. 500 Hz.
    func setWideDataFilter() {
        setFilter(code: RigFilter.wideDataCode, shift: nil)
    }

    // MARK: Satelity

    private func digits(_ hz: Int) -> String {
        let count = profile.freqDigits
        let value = String(min(hz, count >= 9 ? 999_999_999 : 99_999_999))
        return String(repeating: "0", count: max(0, count - value.count)) + value
    }

    /// Split: ST1 (FT-991A, FT-710, FTDX10/101). Tryb VFO B: FTDX101 - MD1, pozostałe - zamiana VFO (SV), MD0, SV.
    func satPrepare(_ layout: SatLayout, rxMode: RigMode?, txMode: RigMode?) {
        if let rxMode { sendText("MD0\(rxMode.rawValue);", quiet: false) }
        guard layout == .split else {
            if layout == .satMode { onLog?(L("! Tryb satelitarny MAIN/SUB przez CAT Yaesu niedostępny - użyj splitu albo dwóch radiostacji")) }
            return
        }
        if let txMode {
            sendText(profile.model.contains("FTDX101") || isFTX1 ? "MD1\(txMode.rawValue);" : "SV;MD0\(txMode.rawValue);SV;", quiet: false)
        }
        sendText("ST1;", quiet: false)
    }

    func satUpdate(_ layout: SatLayout, rx: Int?, tx: Int?) {
        var command = ""
        if let rx { command += "FA" + digits(rx) + ";" }
        if layout == .split, let tx { command += "FB" + digits(tx) + ";" }
        if !command.isEmpty { sendText(command) }
    }

    func satFinish(_ layout: SatLayout) {
        if layout == .split { sendText("ST0;", quiet: false) }
    }

    /// Przemiennik: OS0 - kierunek przesunięcia (wielkość z ustawień radia - ARS / menu pasma),
    /// CN00nnn - ton, CT01 - CTCSS z blokadą szumów (TSQL).
    func setRepeater(shiftHz: Int, toneHz: Double?) {
        sendText("OS0\(shiftHz == 0 ? 0 : (shiftHz > 0 ? 1 : 2));", quiet: false)
        if let toneHz, let n = CTCSS.index(toneHz, in: CTCSS.tones) {
            sendText(String(format: "CN00%03ld;CT01;", n), quiet: false)
        } else {
            sendText("CT00;", quiet: false)
        }
    }

    /// CN00nnn - numer tonu (000-049), CT02 - koder CTCSS (FT-991A; w innych radiach może się różnić).
    func setCTCSS(_ hz: Double?, layout: SatLayout) {
        guard let hz else { sendText("CT00;", quiet: false); return }
        guard let n = CTCSS.index(hz, in: CTCSS.tones) else { return }
        sendText(String(format: "CN00%03ld;CT02;", n), quiet: false)
    }

    override func parse(_ token: String) {
        if token == "?" {
            if filterUnanswered >= 3 { filterRefused = true }
            onLog?("← ? " + L("(radio odrzuciło komendę)"))
            return
        }
        let cmd = token.prefix(2), args = token.dropFirst(2)
        switch cmd {
        case "FA": if let hz = Int(args) { onReading?(RigReading(freqHz: hz)) }
        case "MD":                                           // "MD0x" - VFO główne
            if let last = args.last, let mode = RigMode(rawValue: String(last)) {
                self.mode = mode
                onReading?(RigReading(mode: mode))
            }
        case "SH":
            filterUnanswered = 0
            if isFT710, let code = RigFilter.parseWidth(token) { onReading?(RigReading(filterCode: code)) }
        case "IS": if isFT710, let hz = RigFilter.parseShift(token) { onReading?(RigReading(ifShift: hz)) }
        case "TX": onReading?(RigReading(transmitting: args != "0"))
        case "RM":                                          // "RM5nnn000" - PO, "RM6nnn000" - SWR (tabele FT-710)
            guard let id = args.first, let value = Int(args.dropFirst().prefix(3)) else { return }
            if id == "5" {
                let watts = MeterCalibration.interpolate(value, MeterCalibration.powerWatts) * Double(profile.ratedPower) / 100
                onReading?(RigReading(watts: watts, raw: "PO \(value)"))
            } else if id == "6" {
                onReading?(RigReading(swr: MeterCalibration.interpolate(value, MeterCalibration.swr), raw: "SWR \(value)"))
            } else if id == "4" {                            // ALC 0-255 (pełna skala miernika ALC)
                onReading?(RigReading(alc: Double(min(value, 255)) / 255, raw: "ALC \(value)"))
            }
        case "PC":                                           // FTX-1: "PC1nnn" / "PC2nnn" (głowica / SPA-1)
            if isFTX1, args.count == 4, let head = args.first {
                let amp = head == "2"
                if ftx1HasAmp != amp {
                    ftx1HasAmp = amp
                    onLog?(amp ? L("FTX-1: wzmacniacz SPA-1 (Optima) - moc do 100 W, skrzynka antenowa")
                               : L("FTX-1: sama głowica (Field) - moc do 10 W, bez skrzynki antenowej"))
                }
            }
            let digits = isFTX1 && args.count == 4 ? args.dropFirst() : args
            if let watts = Int(digits) { onReading?(RigReading(powerSetting: watts)) }
        case "AC": if let last = args.last { onReading?(RigReading(tunerOn: last != "0")) }
        case "SM":                                           // "SM0nnn" - 0-255 (tabela FT-710)
            if let raw = Int(args.dropFirst()) {
                onReading?(RigReading(signalDB: MeterCalibration.interpolate(raw, MeterCalibration.sMeterDB)))
            }
        case "ID": onReading?(RigReading(info: "ID " + args)); onLog?("← " + token + ";")
        default: break
        }
    }
}

// MARK: Kenwood i Elecraft

@MainActor
final class KenwoodDriver: SemicolonRigDriver, RigDriver {
    private var lastMD = 0
    private var dataOn = false

    private var elecraft: Bool { profile.proto == .elecraft }
    private var usesDA: Bool { profile.dataCommand && !elecraft }

    override func start() {
        port.sendOnTerminate = "RX;"
        sendText("AI0;ID;", quiet: false)
    }

    /// Ostatnie odpytanie było podczas nadawania - odpowiedź SM to wtedy moc, nie sygnał.
    private var metersOn = false
    var hasPowerMeter: Bool { !elecraft }

    func poll(meters: Bool, slow: Bool) {
        metersOn = meters
        var command = "FA;MD;" + (usesDA ? "DA;" : "")
        if meters { command += elecraft ? "SW;" : "RM;SM0;" }          // Elecraft: SWR×10; Kenwood: miernik i PO
        else { command += elecraft ? "SM;" : "SM0;" }                  // S-metr
        if slow { command += elecraft ? "PC;" : "PC;AC;" }
        sendText(command)
    }

    func setPower(_ watts: Int) { sendText(String(format: "PC%03ld;", min(max(watts, 5), profile.ratedPower)), quiet: false) }
    /// Kenwood AC P1 P2 P3: P2 - tuner przy nadawaniu. Elecraft - tuner tylko z panelu radia.
    func setTuner(_ on: Bool) { if !elecraft { sendText(on ? "AC110;" : "AC000;", quiet: false) } }
    func startTune() { if !elecraft { sendText("AC111;", quiet: false) } }
    /// Odbiór i nadawanie na wybranym VFO (FR - odbiór, FT - nadawanie).
    func selectVFO(_ vfo: RigVFO) { sendText(vfo == .a ? "FR0;FT0;" : "FR1;FT1;", quiet: false) }
    /// TS-990: odbiornik główny/pomocniczy (CB0/CB1).
    func selectReceiver(main: Bool) { if !elecraft { sendText(main ? "CB0;" : "CB1;", quiet: false) } }
    /// Elecraft: przycisk A/B (SWT11). Kenwood nie ma komendy zamiany - bez działania, z informacją.
    func exchangeReceivers() {
        if elecraft { sendText("SWT11;", quiet: false) } else { onLog?(L("! Zamiana MAIN ⇄ SUB niedostępna przez CAT w tym radiu")) }
    }

    /// Kenwood: TX1 - nadawanie z wejścia danych (USB/ACC), czyli dźwięk z Maca; Elecraft: TX.
    /// TS-480/TS-2000 i emulatory (QRP Labs, (tr)uSDX - bez komendy DA): zwykłe TX.
    func ptt(_ on: Bool) { sendText(on ? (elecraft || !usesDA ? "TX;" : "TX1;") : "RX;", quiet: false) }

    var cwKeyer: RigCWKeyer { .text(limit: 24) }
    /// KY + spacja + tekst (Kenwood dopełnia do 24 znaków).
    func sendMorse(_ text: String) {
        let body = elecraft ? text : text.padding(toLength: 24, withPad: " ", startingAt: 0)
        sendText("KY " + body + ";", quiet: false)
    }
    func setKeyerSpeed(_ wpm: Int) { sendText(String(format: "KS%03ld;", min(max(wpm, 4), 60)), quiet: false) }
    func stopMorse() { sendText("RX;", quiet: false) }

    func setFrequency(_ hz: Int) {
        sendText("FA" + String(format: "%011ld", hz) + ";", quiet: false)
    }

    // MARK: Satelity

    /// Split: odbiór VFO A (FR0), nadawanie VFO B (FT1); tryb VFO B - FR1, MD, FR0.
    /// TS-2000: tryb satelitarny (SA) wymaga ustawień w radiu - tu split albo dwa radia.
    func satPrepare(_ layout: SatLayout, rxMode: RigMode?, txMode: RigMode?) {
        if let rxMode { setMode(rxMode, hz: 0) }
        guard layout == .split, !elecraft else {
            if layout == .satMode { onLog?(L("! Tryb satelitarny MAIN/SUB przez CAT Kenwood niedostępny w QSO Studio - użyj splitu, dwóch radiostacji albo Hamlib")) }
            if layout == .split, elecraft { sendText("FT1;", quiet: false) }
            return
        }
        if let txMode {
            sendText("FR1;", quiet: false)
            setMode(txMode, hz: 0)
        }
        sendText("FR0;FT1;", quiet: false)
    }

    func satUpdate(_ layout: SatLayout, rx: Int?, tx: Int?) {
        var command = ""
        if let rx { command += "FA" + String(format: "%011ld", rx) + ";" }
        if layout == .split, let tx { command += "FB" + String(format: "%011ld", tx) + ";" }
        if !command.isEmpty { sendText(command) }
    }

    func satFinish(_ layout: SatLayout) {
        if layout == .split { sendText(elecraft ? "FT0;" : "FR0;FT0;", quiet: false) }
    }

    /// Przemiennik: OS - kierunek przesunięcia, OF - przesunięcie (Hz), CN + CT1 - ton z blokadą szumów (TSQL).
    func setRepeater(shiftHz: Int, toneHz: Double?) {
        guard !elecraft else { return }
        sendText("OS\(shiftHz == 0 ? 0 : (shiftHz > 0 ? 1 : 2));", quiet: false)
        if shiftHz != 0 { sendText(String(format: "OF%011ld;", abs(shiftHz)), quiet: false) }
        if let toneHz, let n = CTCSS.index(toneHz, in: CTCSS.kenwood) {
            sendText(String(format: "CN%02ld;TO0;CT1;", n + 1), quiet: false)
        } else {
            sendText("TO0;CT0;", quiet: false)
        }
    }

    /// TN - numer tonu z listy 42 tonów Kenwood (01-42), TO1 - koder włączony.
    func setCTCSS(_ hz: Double?, layout: SatLayout) {
        guard !elecraft else { return }
        guard let hz else { sendText("TO0;", quiet: false); return }
        guard let n = CTCSS.index(hz, in: CTCSS.kenwood) else {
            onLog?(L("! Ton {1} Hz spoza listy tonów Kenwood", String(format: "%.1f", hz)))
            return
        }
        sendText(String(format: "TN%02ld;TO1;", n + 1), quiet: false)
    }

    func setMode(_ mode: RigMode, hz: Int) {
        let md: Int
        var data = false
        switch mode {
        case .lsb: md = 1
        case .usb: md = 2
        case .cwU: md = 3
        case .cwL: md = 7
        case .fm, .fmN: md = 4
        case .am, .amN: md = 5
        case .rttyL: md = 6
        case .rttyU: md = 9
        case .dataU: md = elecraft ? 6 : 2; data = !elecraft
        case .dataL: md = elecraft ? 9 : 1; data = !elecraft
        case .dataFM: md = 4; data = !elecraft
        }
        var command = "MD\(md);"
        if usesDA { command += data ? "DA1;" : "DA0;" }
        sendText(command, quiet: false)
    }

    override func parse(_ token: String) {
        if token == "?" { onLog?("← ? " + L("(radio odrzuciło komendę)")); return }
        let cmd = token.prefix(2), args = token.dropFirst(2)
        switch cmd {
        case "FA": if let hz = Int(args) { onReading?(RigReading(freqHz: hz)) }
        case "MD": if let md = Int(args.prefix(1)) { lastMD = md; publishMode() }
        case "DA": dataOn = args.hasPrefix("1"); publishMode()
        case "SW":                                           // Elecraft: SWR × 10
            if let value = Int(args) { onReading?(RigReading(swr: Double(value) / 10, raw: "SW \(value)")) }
        case "RM":                                           // Kenwood: "RM1nnnn" - SWR w kreskach 0-30
            if args.first == "1", let dots = Int(args.dropFirst()) {
                onReading?(RigReading(swr: Self.swrFromDots(dots), raw: "RM1 \(dots)"))
            } else if args.first == "3", let dots = Int(args.dropFirst()) {   // ALC w kreskach 0-30 (gdy wybrany miernik ALC)
                onReading?(RigReading(alc: Double(min(dots, 30)) / 30, raw: "ALC \(dots)"))
            }
        case "SM":
            if elecraft {                                    // K3/K4/KX: 0-21, S9 ≈ 9 (przybliżenie)
                if let n = Int(args) { onReading?(RigReading(signalDB: n <= 9 ? -54 + Double(n) * 6 : Double(n - 9) * 5)) }
            } else if let dots = Int(args.dropFirst()) {
                if metersOn {                                // nadawanie: moc w kreskach 0-30
                    onReading?(RigReading(watts: Double(min(dots, 30)) / 30 * Double(profile.ratedPower), raw: "PO \(dots)"))
                } else {                                     // odbiór: 0-15 = S0-S9, 15-30 = do S9+60
                    let d = Double(min(max(dots, 0), 30))
                    onReading?(RigReading(signalDB: d <= 15 ? -54 + d * 54 / 15 : (d - 15) * 4))
                }
            }
        case "PC": if let watts = Int(args) { onReading?(RigReading(powerSetting: watts)) }
        case "AC": if args.count >= 2 { onReading?(RigReading(tunerOn: Array(args)[1] != "0")) }
        case "ID": onReading?(RigReading(info: "ID " + args)); onLog?("← " + token + ";")
        default: break
        }
    }

    /// Skala SWR Kenwood (kreski 0-30): 1,0 - 1,5 - 2 - 3 - ∞ (przybliżenie).
    static func swrFromDots(_ dots: Int) -> Double {
        let table: [(Double, Double)] = [(0, 1.0), (4, 1.5), (8, 2.0), (12, 3.0), (30, 10.0)]
        let d = Double(min(max(dots, 0), 30))
        for i in 1..<table.count where d <= table[i].0 {
            let (x0, y0) = table[i - 1], (x1, y1) = table[i]
            return y0 + (d - x0) / (x1 - x0) * (y1 - y0)
        }
        return 10
    }

    private func publishMode() {
        let mode: RigMode?
        switch lastMD {
        case 1: mode = dataOn ? .dataL : .lsb
        case 2: mode = dataOn ? .dataU : .usb
        case 3: mode = .cwU
        case 4: mode = dataOn ? .dataFM : .fm
        case 5: mode = .am
        case 6: mode = elecraft ? .dataU : .rttyL
        case 7: mode = .cwL
        case 9: mode = elecraft ? .dataL : .rttyU
        default: mode = nil
        }
        if let mode { onReading?(RigReading(mode: mode)) }
    }
}

// MARK: Icom CI-V (IC-7300, IC-705, IC-9700, IC-7610…)

@MainActor
final class IcomDriver: SerialRigDriver, RigDriver {
    private static let controller: UInt8 = 0xE0
    private var bytes: [UInt8] = []
    private var baseMode: UInt8 = 0x01
    private var dataOn = false
    private var address: UInt8 { UInt8(truncatingIfNeeded: profile.civAddress) }
    /// Komenda 26 (tryb + DATA + filtr naraz, nowsze Icomy: IC-7300MK2, IC-705, IC-9700, IC-7610, IC-905, IC-7300
    /// z nowym firmware). nil - jeszcze nie wiadomo; false - radio odrzuciło (NG), zostaje 06 + 1A 06.
    private var supportsMode26: Bool?
    /// Tryb wysłany komendą 26 - powtórzony starym sposobem, jeśli radio jej nie zna.
    private var pendingMode26: (code: UInt8, data: Bool)?
    private var lastRejectedCommand: UInt8?
    private var mode26Candidate: Bool {
        ["7300", "705", "9700", "7610", "905", "7851"].contains { profile.model.contains($0) } && profile.dataCommand
    }

    override func start() {
        port.sendOnTerminateBytes = frame([0x1C, 0x00, 0x00])        // zamknięcie programu kończy nadawanie
        poll(meters: false, slow: true)
    }

    override func close() {
        if scopeOutput { port.writeNow(bytes: frame([0x27, 0x11, 0x00])) }   // radio przestaje wysyłać widmo
        scopeOutput = false
        onScopeData = nil
        commands.removeAll()
        polls.removeAll()
        awaiting = nil
        super.close()
    }

    // MARK: Skop przez CI-V (IC-7300, IC-7300MK2, IC-705, IC-9700, IC-7610, IC-905)

    /// Ramki widma 27 00 bez komendy i podkomendy: [main/sub, nr części, liczba części, dane…].
    var onScopeData: (([UInt8]) -> Void)?
    private(set) var scopeOutput = false

    /// 27 10 01 - skop radia włączony, 27 11 01/00 - wysyłanie danych widma przez CI-V.
    /// Wyłączenie nie gasi skopu na ekranie radia (27 10 zostaje), tylko kończy transmisję danych.
    func setScopeOutput(_ on: Bool) {
        guard on != scopeOutput else { return }
        scopeOutput = on
        if on { enqueue([0x27, 0x10, 0x01]) }
        enqueue([0x27, 0x11, on ? 0x01 : 0x00])
        onLog?(on ? L("→ CI-V: dane skopu włączone") : L("→ CI-V: dane skopu wyłączone"))
    }

    /// 27 1A 00 xx - prędkość przemiatania skopu: 00 szybko, 01 średnio, 02 wolno.
    func setScopeSweepSpeed(_ speed: Int) {
        enqueue([0x27, 0x1A, 0x00, UInt8(min(max(speed, 0), 2))])
    }

    // MARK: Kolejka CI-V (za CAT2RIG): jedna ramka naraz, następna po odpowiedzi radia albo po 0,3 s.
    // Kilka ramek wysłanych naraz radio gubi (zwłaszcza przy 115200 Bd i przy ruchu „transceive”),
    // co wyglądało jak zawieszone połączenie i brak odczytów SWR/mocy.

    private var commands: [[UInt8]] = []                   // komendy użytkownika - pierwszeństwo
    private var polls: [[UInt8]] = []                      // odpytywanie
    private var awaiting: (cmd: UInt8, serial: Int, body: [UInt8])?
    private var serial = 0
    /// Radio odrzuciło odczyt tunera (1C 01 → NG), np. IC-9700, IC-705, IC-905 bez wbudowanego tunera:
    /// odtąd bez odpytywania tunera (dotąd NG co kilka sekund zapełniało Dziennik CAT).
    private var noTuner = false

    private func enqueue(_ body: [UInt8]) {
        commands.append(body)
        pump()
    }

    private func pump() {
        guard awaiting == nil else { return }
        let body: [UInt8]
        if !commands.isEmpty { body = commands.removeFirst() }
        else if !polls.isEmpty { body = polls.removeFirst() }
        else { return }
        serial += 1
        let current = serial
        awaiting = (body[0], current, body)
        port.write(bytes: frame(body))
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 300_000_000)
            guard let self, self.awaiting?.serial == current else { return }
            self.awaiting = nil                                // brak odpowiedzi - następna ramka
            self.pump()
        }
    }

    func poll(meters: Bool, slow: Bool) {
        guard polls.isEmpty else { return }                    // poprzednie odpytanie jeszcze trwa
        var list: [[UInt8]] = [[0x03], [0x04], [0x1C, 0x00]]
        if profile.dataCommand { list.append([0x1A, 0x06]) }
        if meters {
            if profile.powerMeter { list += [[0x15, 0x11], [0x15, 0x13]] }  // PO, ALC
            list.append([0x15, 0x12])                          // SWR
        } else {
            list.append([0x15, 0x02])                          // S-metr
        }
        if slow {
            list.append([0x14, 0x0A])                          // moc
            if !noTuner { list.append([0x1C, 0x01]) }          // tuner
        }
        polls = list
        pump()
    }

    func setPower(_ watts: Int) {
        let level = min(max(watts, 1), profile.ratedPower) * 255 / profile.ratedPower
        enqueue([0x14, 0x0A] + Self.bcd4(level))
        onLog?(L("→ CI-V: moc {1} W", watts))
    }

    func setTuner(_ on: Bool) { enqueue([0x1C, 0x01, on ? 0x01 : 0x00]) }
    func startTune() { enqueue([0x1C, 0x01, 0x02]); onLog?("→ CI-V: TUNE") }
    func selectVFO(_ vfo: RigVFO) {
        enqueue([0x07, vfo == .a ? 0x00 : 0x01])
        onLog?("→ CI-V: VFO " + vfo.rawValue)
    }
    /// IC-9700/IC-9100/IC-7610: odbiornik Main (07 D0) albo Sub (07 D1).
    func selectReceiver(main: Bool) {
        enqueue([0x07, main ? 0xD0 : 0xD1])
        onLog?(main ? "→ CI-V: MAIN" : "→ CI-V: SUB")
    }

    /// 07 B0 - zamiana pasm MAIN i SUB (IC-9700, IC-9100, IC-910H, IC-7610).
    func exchangeReceivers() {
        enqueue([0x07, 0xB0])
        onLog?("→ CI-V: MAIN ⇄ SUB")
    }

    var hasPowerMeter: Bool { true }

    /// Poziom 0000-0255 jako dwa bajty BCD.
    static func bcd4(_ value: Int) -> [UInt8] {
        let v = min(max(value, 0), 9999)
        return [UInt8((v / 1000) << 4 | (v / 100 % 10)), UInt8((v / 10 % 10) << 4 | v % 10)]
    }

    static func fromBCD4(_ bytes: ArraySlice<UInt8>) -> Int? {
        guard bytes.count >= 2 else { return nil }
        let hi = bytes[bytes.startIndex], lo = bytes[bytes.startIndex + 1]
        return Int(hi >> 4) * 1000 + Int(hi & 0x0F) * 100 + Int(lo >> 4) * 10 + Int(lo & 0x0F)
    }

    /// Skala SWR Icom (0-255): 0 = 1,0; 48 = 1,5; 80 = 2,0; 120 = 3,0 (instrukcje CI-V IC-7300/IC-705).
    static func swr(fromLevel level: Int) -> Double {
        MeterTable.interpolate(Double(level), [(0, 1.0), (48, 1.5), (80, 2.0), (120, 3.0), (255, 10.0)])
    }

    /// Miernik PO Icom (15 11, 0-255) -> ułamek mocy maksymalnej. Kalibracja Hamlib 4.7 (IC-7300), za CAT2RIG.
    static func powerFraction(fromLevel level: Int) -> Double {
        MeterTable.interpolate(Double(level), [(0, 0), (21, 0.05), (43, 0.10), (65, 0.15), (83, 0.20), (95, 0.25),
                                               (105, 0.30), (114, 0.35), (124, 0.40), (143, 0.50), (183, 0.75),
                                               (213, 1.0), (255, 1.2)])
    }

    /// S-metr Icom (15 02, 0-255) -> dB względem S9. Kalibracja Hamlib 4.7 (IC-7300), za CAT2RIG.
    static func signalDB(fromLevel level: Int) -> Double {
        MeterTable.interpolate(Double(level), [(0, -54), (10, -48), (30, -36), (60, -24), (90, -12), (120, 0), (241, 60)])
    }

    func ptt(_ on: Bool) {
        guard profile.catPTT else {
            if on { onLog?(L("! To radio nie ma PTT przez CI-V - użyj PTT z mikrofonu albo linii RTS/DTR interfejsu")) }
            return
        }
        if on {
            enqueue([0x1C, 0x00, 0x01])
        } else {
            // odbiór ma pierwszeństwo przed wszystkim w kolejce. Gdy radio jest w trakcie odpowiedzi na poprzednią
            // ramkę, RX idzie od razu i jeszcze raz po tej odpowiedzi - wysłane w jej trakcie potrafi zginąć (radio
            // zostawało wtedy na nadawaniu)
            commands.removeAll { $0.first == 0x17 || $0 == [0x1C, 0x00, 0x01] || $0 == [0x1C, 0x00, 0x00] }
            if awaiting != nil { port.write(bytes: frame([0x1C, 0x00, 0x00])) }
            commands.insert([0x1C, 0x00, 0x00], at: 0)
            pump()
        }
        onLog?(on ? "→ CI-V: TX" : "→ CI-V: RX")
    }

    var cwKeyer: RigCWKeyer { .text(limit: 30) }
    func sendMorse(_ text: String) {
        enqueue([0x17] + Array(text.uppercased().utf8.prefix(30)))
        onLog?("→ CI-V: CW „\(text)”")
    }
    /// Prędkość klucza: 14 0C, poziom 0000–0255 (BCD) dla 6–48 WPM.
    func setKeyerSpeed(_ wpm: Int) {
        let level = (min(max(wpm, 6), 48) - 6) * 255 / 42
        enqueue([0x14, 0x0C, UInt8(level / 100), UInt8((level / 10 % 10) << 4 | level % 10)])
    }
    func stopMorse() { enqueue([0x17, 0xFF]) }

    /// Najpierw 07 (bez danych): z trybu pamięci na VFO - w pamięci radio nie przyjmie częstotliwości
    /// (w trybie VFO komenda nic nie zmienia). Za CAT2RIG.
    /// Ostatnie przełączenie na VFO (07) - przy szybkim strojeniu (kółko, skop) nie powtarzamy go przed każdą
    /// częstotliwością: każda ramka CI-V czeka na odpowiedź radia, a druga komenda podwajała opóźnienie.
    private var lastVFOSelect = Date.distantPast

    func setFrequency(_ hz: Int) {
        // ruch kółkiem: w kolejce zostaje tylko ostatnia częstotliwość
        commands.removeAll { $0.first == 0x05 }               // czekające 07 zostaje (jest przed 05)
        if Date().timeIntervalSince(lastVFOSelect) > 3, !commands.contains([0x07]) { commands.append([0x07]) }
        lastVFOSelect = Date()
        enqueue([0x05] + Self.bcd(hz))
        onLog?(L("→ CI-V: częstotliwość {1} Hz", hz))
    }

    func setMode(_ mode: RigMode, hz: Int) {
        let pair: (UInt8, Bool)
        switch mode {
        case .lsb: pair = (0x00, false)
        case .usb: pair = (0x01, false)
        case .am, .amN: pair = (0x02, false)
        case .cwU: pair = (0x03, false)
        case .cwL: pair = (0x07, false)
        case .rttyL: pair = (0x04, false)
        case .rttyU: pair = (0x08, false)
        case .fm, .fmN: pair = (0x05, false)
        case .dataL: pair = (0x00, true)
        case .dataU: pair = (0x01, true)
        case .dataFM: pair = (0x05, true)
        }
        let (code, data) = pair
        let via26 = mode26Candidate && supportsMode26 != false
        if via26 {
            // 26 00 <tryb> <DATA 00/01> <filtr 01> - jedna komenda, radio nie gubi DATA po zmianie trybu
            pendingMode26 = (code, data)
            enqueue([0x26, 0x00, code, data ? 0x01 : 0x00, 0x01])
        } else {
            enqueueLegacyMode(code: code, data: data)
        }
        onLog?(L("→ CI-V: tryb {1}", mode.label))
        verifyMode(code: code, data: data, via26: via26)
    }

    private var modeCheckSerial = 0

    /// BK-IN odczytany z radia (CI-V 16 47): 0 wył., 1 semi, 2 full; nil - jeszcze bez odpowiedzi.
    private(set) var breakIn: Int?

    /// Odczyt BK-IN (odpowiedź po chwili w `breakIn`) - do „Sprawdź radio” w CW.
    func requestBreakIn() {
        breakIn = nil
        enqueue([0x16, 0x47])
    }

    /// Włączenie BK-IN (semi) - „Popraw” w „Sprawdź radio”.
    func setBreakIn(_ value: Int) {
        enqueue([0x16, 0x47, UInt8(max(0, min(2, value)))])
    }

    /// Po 1,5 s sprawdzenie odczytu z radia: gdy tryb / DATA się nie zgadza, druga próba drugim sposobem
    /// (26 → 06 + 1A 06). Część IC-7300 przyjmuje komendę 26 (FB), ale jej nie wykonuje.
    private func verifyMode(code: UInt8, data: Bool, via26: Bool) {
        modeCheckSerial += 1
        let serial = modeCheckSerial
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            guard let self, self.modeCheckSerial == serial else { return }
            let ok = self.baseMode == code && (!self.profile.dataCommand || self.dataOn == data)
            guard !ok else { return }
            if via26 {
                self.supportsMode26 = false
                self.onLog?(L("CI-V: radio nie wykonało komendy 26 - tryb przez 06 i 1A 06"))
                self.enqueueLegacyMode(code: code, data: data)
            } else {
                self.onLog?(L("! CI-V: radio nie przeszło w żądany tryb (06 / 1A 06) - sprawdź adres CI-V i ustawienia CI-V w radiu"))
            }
        }
    }

    /// Tryb starym sposobem: 06 <tryb>, potem 1A 06 <DATA> <filtr DATA>.
    private func enqueueLegacyMode(code: UInt8, data: Bool) {
        enqueue([0x06, code])
        if profile.dataCommand { enqueue([0x1A, 0x06, data ? 0x01 : 0x00, data ? 0x01 : 0x00]) }
    }

    // MARK: Satelity

    /// Radia z komendą 25 (częstotliwość VFO niewybranego) - nadawanie bez przełączania VFO.
    /// IC-9700 nie wlicza się: tam „VFO niewybrane” to drugie pasmo (MAIN/SUB), a nie VFO B.
    private var hasUnselectedVFO: Bool {
        !isDualBand && ["7300", "705", "7610", "905", "7851"].contains { profile.model.contains($0) }
    }

    /// Radia dwupasmowe z MAIN i SUB (IC-9700, IC-910H, IC-9100): nadawanie między pasmami tylko w trybie
    /// satelitarnym (MAIN nadaje, SUB odbiera). Zwykły split VFO A/B działa tam w obrębie jednego pasma - ustawiał
    /// nadawanie na niewłaściwym pasmie i bez trybu nadawania (FM zamiast LSB).
    private var isDualBand: Bool { ["9700", "910", "9100"].contains { profile.model.contains($0) } }

    /// Wybór układu dla satelitów robi RigController (split → tryb satelitarny w IC-9700); tu split to zawsze
    /// VFO A/B w jednym paśmie - potrzebny np. do przemienników.
    private func effective(_ layout: SatLayout) -> SatLayout { layout }

    private static func modeCode(_ mode: RigMode) -> UInt8 {
        switch mode {
        case .lsb, .dataL: return 0x00
        case .usb, .dataU: return 0x01
        case .am, .amN: return 0x02
        case .cwU: return 0x03
        case .cwL: return 0x07
        case .rttyL: return 0x04
        case .rttyU: return 0x08
        case .fm, .fmN, .dataFM: return 0x05
        }
    }

    /// Komendy satelitarne czekające w kolejce - przy nowej aktualizacji zastępowane (bez narastania opóźnienia).
    /// Tylko zapisy częstotliwości - wybór VFO z przygotowania (07 00 / 07 01 przy ustawianiu trybów) zostaje,
    /// inaczej tryb nadawania trafiał na VFO odbioru.
    private static func isSatCommand(_ body: [UInt8]) -> Bool {
        guard let first = body.first else { return false }
        return first == 0x05 || first == 0x25
    }

    /// Split: 0F 01; tryb VFO B - przełączenie na B, 06, powrót na A. Tryb satelitarny: 16 5A 01 (IC-9700, IC-910H…),
    /// tryby: MAIN (07 D0) - nadawanie, SUB (07 D1) - odbiór.
    func satPrepare(_ requested: SatLayout, rxMode: RigMode?, txMode: RigMode?) {
        let layout = effective(requested)
        if layout != requested {
            onLog?(L("→ CI-V: {1} - half-duplex przez tryb satelitarny (MAIN nadaje, SUB odbiera)", profile.model))
        }
        switch layout {
        case .split:
            enqueue([0x07, 0x00])
            if let rxMode { enqueue([0x06, Self.modeCode(rxMode)]) }
            if let txMode { enqueue([0x07, 0x01]); enqueue([0x06, Self.modeCode(txMode)]); enqueue([0x07, 0x00]) }
            enqueue([0x0F, 0x01])
            onLog?(L("→ CI-V: split - odbiór VFO A, nadawanie VFO B"))
        case .satMode:
            enqueue([0x16, 0x5A, 0x01])
            if let txMode { enqueue([0x07, 0xD0]); enqueue([0x06, Self.modeCode(txMode)]) }
            enqueue([0x07, 0xD1])
            if let rxMode { enqueue([0x06, Self.modeCode(rxMode)]) }
            onLog?(L("→ CI-V: tryb satelitarny - MAIN nadawanie, SUB odbiór"))
        case .rxOnly, .twoRadios:
            if let rxMode { enqueue([0x06, Self.modeCode(rxMode)]) }
        }
    }

    /// Sekwencje zaczynają się od jawnego wyboru VFO / odbiornika - po zastąpieniu w kolejce stan radia się nie rozjedzie,
    /// a kończą na odbiorze (odczyt częstotliwości = odbiór, do strojenia gałką).
    func satUpdate(_ requested: SatLayout, rx: Int?, tx: Int?) {
        let layout = effective(requested)
        // poprzednia aktualizacja jeszcze w kolejce (radio nie nadąża) - pomijamy tę sekundę zamiast wycinać
        // jej komendy: wycięcie zapisu po przełączeniu na VFO B zostawiało radio na VFO B z częstotliwością odbioru
        if commands.contains(where: { Self.isSatCommand($0) || $0.first == 0x07 }) { return }
        switch layout {
        case .split:
            if hasUnselectedVFO {
                if let rx { enqueue([0x05] + Self.bcd(rx)) }
                if let tx { enqueue([0x25, 0x01] + Self.bcd(tx)) }
            } else {
                // przełączenie VFO tylko wtedy, gdy zmienia się nadawanie (IC-706MKIIG i starsze - bez komendy 25)
                if let tx { enqueue([0x07, 0x01]); enqueue([0x05] + Self.bcd(tx)); enqueue([0x07, 0x00]) }
                if let rx { enqueue([0x05] + Self.bcd(rx)) }
            }
        case .satMode:
            if let tx { enqueue([0x07, 0xD0]); enqueue([0x05] + Self.bcd(tx)); enqueue([0x07, 0xD1]) }
            if let rx { enqueue([0x05] + Self.bcd(rx)) }
        case .rxOnly, .twoRadios:
            if let rx { enqueue([0x05] + Self.bcd(rx)) }
        }
    }

    func satTXSwitchesVFO(_ requested: SatLayout) -> Bool {
        let layout = effective(requested)
        return layout == .satMode || (layout == .split && !hasUnselectedVFO)
    }

    func satFinish(_ requested: SatLayout) {
        let layout = effective(requested)
        commands.removeAll { Self.isSatCommand($0) }
        switch layout {
        case .split: enqueue([0x07, 0x00]); enqueue([0x0F, 0x00])       // zawsze z powrotem na VFO A
        case .satMode: enqueue([0x16, 0x5A, 0x00]); enqueue([0x07, 0xD0])
        default: break
        }
    }

    /// Przemiennik: 0F 10 / 11 / 12 - simpleks / DUP− / DUP+, 0D - przesunięcie (BCD w setkach Hz),
    /// 1B 00 i 1B 01 - ton (nadawania i TSQL), 16 43 01 - TSQL (FM-TSQ), 16 42 00 - bez samego tonu (FM-T).
    func setRepeater(shiftHz: Int, toneHz: Double?) {
        if shiftHz != 0 {
            let v = abs(shiftHz) / 100
            func b(_ x: Int) -> UInt8 { UInt8((x / 10) << 4 | (x % 10)) }
            enqueue([0x0D, b(v % 100), b(v / 100 % 100), b(v / 10_000 % 100)])
        }
        enqueue([0x0F, shiftHz == 0 ? 0x10 : (shiftHz < 0 ? 0x11 : 0x12)])
        if let toneHz {
            enqueue([0x1B, 0x00, 0x00] + CTCSS.bcd(toneHz))
            enqueue([0x1B, 0x01, 0x00] + CTCSS.bcd(toneHz))
            enqueue([0x16, 0x42, 0x00])
            enqueue([0x16, 0x43, 0x01])
        } else {
            enqueue([0x16, 0x43, 0x00])
            enqueue([0x16, 0x42, 0x00])
        }
        let dup = shiftHz == 0 ? L("simpleks") : (shiftHz < 0 ? "DUP−" : "DUP+") + String(format: " %.3f MHz", Double(abs(shiftHz)) / 1e6)
        onLog?("→ CI-V: " + dup + (toneHz.map { String(format: ", FM-TSQ %.1f Hz", $0) } ?? ""))
    }

    /// 1B 00 - ton (00 06 70 = 67,0 Hz), 16 42 01 - ton nadawania włączony; na VFO / odbiorniku nadawczym.
    func setCTCSS(_ hz: Double?, layout requested: SatLayout) {
        let layout = effective(requested)
        let toTX: [UInt8]? = layout == .split ? [0x07, 0x01] : (layout == .satMode ? [0x07, 0xD0] : nil)
        let back: [UInt8]? = layout == .split ? [0x07, 0x00] : (layout == .satMode ? [0x07, 0xD1] : nil)
        if let toTX { enqueue(toTX) }
        if let hz { enqueue([0x1B, 0x00, 0x00] + CTCSS.bcd(hz)) }
        enqueue([0x16, 0x42, hz == nil ? 0x00 : 0x01])
        if let back { enqueue(back) }
        onLog?(hz.map { L("→ CI-V: CTCSS {1} Hz", String(format: "%.1f", $0)) } ?? L("→ CI-V: CTCSS wyłączony"))
    }

    private func frame(_ body: [UInt8]) -> [UInt8] {
        [0xFE, 0xFE, address, Self.controller] + body + [0xFD]
    }

    /// Częstotliwość w 5 bajtach BCD, najmłodsze cyfry pierwsze (do 9 999 999 999 Hz).
    static func bcd(_ hz: Int) -> [UInt8] {
        var value = max(hz, 0)
        var result: [UInt8] = []
        for _ in 0..<5 {
            let low = value % 10; value /= 10
            let high = value % 10; value /= 10
            result.append(UInt8(high << 4 | low))
        }
        return result
    }

    static func fromBCD(_ data: ArraySlice<UInt8>) -> Int {
        var hz = 0, multiplier = 1
        for byte in data {
            hz += (Int(byte & 0x0F) + 10 * Int(byte >> 4)) * multiplier
            multiplier *= 100
        }
        return hz
    }

    override func received(_ data: Data) {
        bytes += data
        while let end = bytes.firstIndex(of: 0xFD) {
            let raw = Array(bytes[..<end])
            bytes.removeSubrange(...end)
            guard let start = raw.firstIndex(of: 0xFE) else { continue }
            var body = Array(raw[start...])
            while body.first == 0xFE { body.removeFirst() }        // preambuła FE FE
            handle(body)
        }
        if bytes.count > 1024 { bytes.removeAll() }
    }

    private var reportedForeignAddress = false

    /// Ramka bez preambuły i bez FD: [do, od, komenda, dane…].
    private func handle(_ frame: [UInt8]) {
        // FC - kolizja na magistrali CI-V (np. przy skanowaniu): ramka uszkodzona
        guard frame.count >= 3, !frame.contains(0xFC) else { return }
        let to = frame[0], from = frame[1], cmd = frame[2]
        if loggedReplies < Self.replyLogLimit, from != Self.controller, cmd != 0x27 {   // bez strumienia widma
            loggedReplies += 1
            onLog?("← CI-V " + frame.map { String(format: "%02X", $0) }.joined(separator: " "))
        }
        // odpowiedź z innego adresu niż w profilu - najczęstsza przyczyna „radio nie odpowiada” (IC-7300: 94, MK2: B6)
        if to == Self.controller, from != address, !reportedForeignAddress {
            reportedForeignAddress = true
            onLog?(L("! Radio odpowiada z adresu CI-V {1}, a w profilu jest {2} - popraw adres w oknie Radiostacje.",
                     String(format: "%02X", from), String(format: "%02X", address)))
        }
        // echo własnej komendy (USB CI-V Echo) albo ruch innych urządzeń na szynie - pomijamy
        guard from == address, to == Self.controller || to == 0x00 else { return }
        let payload = frame[3...]
        // odpowiedź na wysłaną ramkę (tę samą komendę) albo FB/FA - następna ramka z kolejki
        if to == Self.controller, let waiting = awaiting, cmd == waiting.cmd || cmd == 0xFB || cmd == 0xFA {
            awaiting = nil
            lastRejectedCommand = cmd == 0xFA ? waiting.cmd : nil
            if cmd == 0xFA, waiting.body == [0x1C, 0x01], !noTuner {
                noTuner = true
                lastRejectedCommand = nil
                onLog?(L("CI-V: radio nie ma tunera (odrzuca 1C 01) - bez odpytywania tunera"))
                pump()
                return
            }
            if waiting.cmd == 0x26, let pending = pendingMode26 {
                pendingMode26 = nil
                if cmd == 0xFA {
                    // radio nie zna komendy 26 - od teraz 06 + 1A 06
                    supportsMode26 = false
                    onLog?(L("CI-V: radio nie obsługuje komendy 26 - tryb przez 06 i 1A 06"))
                    enqueueLegacyMode(code: pending.code, data: pending.data)
                } else if cmd == 0xFB {
                    supportsMode26 = true
                }
            }
            pump()
        }
        switch cmd {
        case 0x00, 0x03:
            guard payload.count >= 4 else { return }
            onReading?(RigReading(freqHz: Self.fromBCD(payload.prefix(5))))
        case 0x01, 0x04:
            guard let mode = payload.first else { return }
            baseMode = mode
            publishMode()
        case 0x16 where payload.first == 0x47 && payload.count >= 2:
            // BK-IN: 00 wył., 01 semi BK-IN, 02 full BK-IN
            breakIn = Int(payload[payload.startIndex + 1])
        case 0x1A:
            guard payload.count >= 2, payload.first == 0x06 else { return }
            dataOn = payload[payload.startIndex + 1] != 0
            publishMode()
        case 0x1C:
            guard payload.count >= 2 else { return }
            let value = payload[payload.startIndex + 1]
            if payload.first == 0x00 { onReading?(RigReading(transmitting: value != 0)) }
            if payload.first == 0x01 { onReading?(RigReading(tunerOn: value != 0)) }
        case 0x15:
            guard let sub = payload.first, let level = Self.fromBCD4(payload.dropFirst()) else { return }
            if sub == 0x02 {                                 // S-metr 0-255 (kalibracja Hamlib)
                onReading?(RigReading(signalDB: Self.signalDB(fromLevel: level)))
            } else if sub == 0x11 {
                onReading?(RigReading(watts: Self.powerFraction(fromLevel: level) * Double(profile.ratedPower), raw: "PO \(level)"))
            } else if sub == 0x12 {
                onReading?(RigReading(swr: Self.swr(fromLevel: level), raw: "SWR \(level)"))
            } else if sub == 0x13 {                          // ALC: 0000 - min, 0120 - koniec strefy ALC
                onReading?(RigReading(alc: min(Double(level) / 120, 1), raw: "ALC \(level)"))
            }
        case 0x14:
            guard payload.first == 0x0A, let level = Self.fromBCD4(payload.dropFirst()) else { return }
            onReading?(RigReading(powerSetting: Int((Double(level) / 255 * Double(profile.ratedPower)).rounded())))
        case 0x27:
            // 27 00 - dane widma (wysyłane bez pytania po 27 11 01); 27 10 / 27 11 - potwierdzenia ustawień
            guard payload.first == 0x00, payload.count > 3 else { return }
            onScopeData?(Array(payload.dropFirst()))
        case 0xFA:
            if let rejected = lastRejectedCommand {
                onLog?(L("← CI-V: NG (radio odrzuciło komendę {1})", String(format: "%02X", rejected)))
            } else {
                onLog?(L("← CI-V: NG (radio odrzuciło komendę)"))
            }
        default:
            break
        }
    }

    private func publishMode() {
        let mode: RigMode?
        switch baseMode {
        case 0x00: mode = dataOn ? .dataL : .lsb
        case 0x01: mode = dataOn ? .dataU : .usb
        case 0x02: mode = .am
        case 0x03: mode = .cwU
        case 0x04: mode = .rttyL
        case 0x05, 0x06, 0x17: mode = dataOn ? .dataFM : .fm      // FM, WFM, DV
        case 0x07: mode = .cwL
        case 0x08: mode = .rttyU
        default: mode = nil
        }
        if let mode { onReading?(RigReading(mode: mode)) }
    }
}

// MARK: Yaesu FT-817/818, FT-857, FT-897 - CAT binarny (za CAT2RIG)

/// Komendy 5-bajtowe [P1 P2 P3 P4 KOD], częstotliwość w BCD (od najstarszej cyfry, krok 10 Hz), port 4800 8N2.
/// Odpowiedzi nie mają ramek - każda komenda odczytu ma znaną długość odpowiedzi; komendy ustawiające
/// w części radiów odsyłają 1 bajt potwierdzenia, który pomijamy krótką przerwą w odczycie.
@MainActor
final class YaesuBinaryDriver: SerialRigDriver, RigDriver {
    private enum Expect { case status, sMeter, power }
    private var expected: [(kind: Expect, length: Int)] = []
    private var bytes: [UInt8] = []
    private var sentAt = Date.distantPast
    /// Do tej chwili przychodzące bajty to potwierdzenia komend ustawiających - pomijane.
    private var ignoreUntil = Date.distantPast
    private var transmitting = false

    static let modes: [UInt8: RigMode] = [
        0x00: .lsb, 0x01: .usb, 0x02: .cwU, 0x03: .cwL, 0x04: .am, 0x06: .fm, 0x08: .fm,
        0x0A: .dataU, 0x0C: .dataFM, 0x82: .cwU, 0x83: .cwL, 0x84: .am, 0x88: .fmN
    ]

    override func start() {
        port.sendOnTerminateBytes = [0, 0, 0, 0, 0x88]                // zamknięcie programu kończy nadawanie
        poll(meters: false, slow: false)
    }

    var hasPowerMeter: Bool { true }

    func poll(meters: Bool, slow: Bool) {
        guard Date() >= ignoreUntil else { return }
        if !expected.isEmpty {
            guard Date().timeIntervalSince(sentAt) > 0.6 else { return }  // poprzednie odpytanie jeszcze trwa
            expected.removeAll()                                           // brak odpowiedzi - od nowa
            bytes.removeAll()
        }
        var out: [UInt8] = [0, 0, 0, 0, 0x03]
        expected.append((.status, 5))
        // 0xE7 - stan odbioru (S-metr w młodszych 4 bitach), 0xF7 - stan nadawania (moc)
        out += [0, 0, 0, 0, transmitting ? 0xF7 : 0xE7]
        expected.append((transmitting ? .power : .sMeter, 1))
        sentAt = Date()
        port.write(bytes: out)
    }

    private func command(_ params: [UInt8], _ code: UInt8, log: String) {
        expected.removeAll()
        bytes.removeAll()
        ignoreUntil = Date().addingTimeInterval(0.15)
        port.write(bytes: params + [code])
        onLog?(log)
    }

    /// 14 074 000 Hz -> [01 40 74 00] (cyfry od najstarszej, jednostki 10 Hz).
    static func bcd(_ hz: Int) -> [UInt8] {
        var value = hz / 10
        var out = [UInt8](repeating: 0, count: 4)
        for i in (0..<4).reversed() {
            let low = value % 10; value /= 10
            let high = value % 10; value /= 10
            out[i] = UInt8(high << 4 | low)
        }
        return out
    }

    static func frequency(_ data: ArraySlice<UInt8>) -> Int? {
        var value = 0
        for byte in data {
            let high = Int(byte >> 4), low = Int(byte & 0x0F)
            guard high <= 9, low <= 9 else { return nil }
            value = value * 100 + high * 10 + low
        }
        return value * 10
    }

    func setFrequency(_ hz: Int) {
        guard hz / 10 < 100_000_000 else { return }
        command(Self.bcd(hz), 0x01, log: L("→ CAT: częstotliwość {1} Hz", hz))
    }

    func setMode(_ mode: RigMode, hz: Int) {
        let code: UInt8
        switch mode {
        case .lsb: code = 0x00
        case .usb: code = 0x01
        case .cwU: code = 0x02
        case .cwL: code = 0x03
        case .am, .amN: code = 0x04
        case .fm, .fmN: code = 0x08
        case .dataU, .dataL, .rttyL, .rttyU: code = 0x0A           // DIG (ustaw DIG MODE w menu radia)
        case .dataFM: code = 0x0C
        }
        command([code, 0, 0, 0], 0x07, log: L("→ CAT: tryb {1}", mode.label))
    }

    func ptt(_ on: Bool) {
        transmitting = on
        command([0, 0, 0, 0], on ? 0x08 : 0x88, log: on ? "→ CAT: TX" : "→ CAT: RX")
    }

    // MARK: Satelity

    /// FT-817/857/897: split 02 (wył. 82), zamiana VFO A/B - 81. Nadawanie na VFO B: 81, częstotliwość, 81.
    func satPrepare(_ layout: SatLayout, rxMode: RigMode?, txMode: RigMode?) {
        if let rxMode { setMode(rxMode, hz: 0) }
        guard layout == .split else {
            if layout == .satMode { onLog?(L("! Tryb satelitarny MAIN/SUB niedostępny w FT-817/857/897 - użyj splitu albo dwóch radiostacji")) }
            return
        }
        if let txMode {
            command([0, 0, 0, 0], 0x81, log: "→ CAT: VFO A/B")
            setMode(txMode, hz: 0)
            command([0, 0, 0, 0], 0x81, log: "→ CAT: VFO A/B")
        }
        command([0, 0, 0, 0], 0x02, log: "→ CAT: SPLIT")
    }

    func satUpdate(_ layout: SatLayout, rx: Int?, tx: Int?) {
        var out: [UInt8] = []
        if let rx, rx / 10 < 100_000_000 { out += Self.bcd(rx) + [0x01] }
        if layout == .split, let tx, tx / 10 < 100_000_000 {
            out += [0, 0, 0, 0, 0x81] + Self.bcd(tx) + [0x01] + [0, 0, 0, 0, 0x81]
        }
        guard !out.isEmpty else { return }
        expected.removeAll()
        bytes.removeAll()
        ignoreUntil = Date().addingTimeInterval(0.3)
        port.write(bytes: out)
    }

    func satTXSwitchesVFO(_ layout: SatLayout) -> Bool { layout == .split }

    func satFinish(_ layout: SatLayout) {
        if layout == .split { command([0, 0, 0, 0], 0x82, log: "→ CAT: SPLIT OFF") }
    }

    /// Przemiennik: 09 - kierunek (09 minus, 49 plus, 89 simpleks), F9 - przesunięcie (BCD w Hz, 8 cyfr),
    /// 0B - ton, 0A 2A - CTCSS z blokadą szumów (TSQL), 0A 8A - wyłączony.
    func setRepeater(shiftHz: Int, toneHz: Double?) {
        command([shiftHz == 0 ? 0x89 : (shiftHz < 0 ? 0x09 : 0x49), 0, 0, 0], 0x09, log: "→ CAT: repeater shift")
        if shiftHz != 0 {
            let v = abs(shiftHz)
            func b(_ x: Int) -> UInt8 { UInt8((x / 10) << 4 | (x % 10)) }
            command([b(v / 1_000_000 % 100), b(v / 10_000 % 100), b(v / 100 % 100), b(v % 100)], 0xF9,
                    log: String(format: "→ CAT: offset %.3f MHz", Double(v) / 1e6))
        }
        if let toneHz {
            let tone = CTCSS.bcd(toneHz)
            command(tone + tone, 0x0B, log: String(format: "→ CAT: CTCSS %.1f Hz", toneHz))
            command([0x2A, 0, 0, 0], 0x0A, log: "→ CAT: TSQL")
        } else {
            command([0x8A, 0, 0, 0], 0x0A, log: L("→ CAT: CTCSS wyłączony"))
        }
    }

    /// 0B - ton (BCD, nadawanie i odbiór), 0A 4A - koder CTCSS, 0A 8A - wyłączony.
    func setCTCSS(_ hz: Double?, layout: SatLayout) {
        if let hz {
            let tone = CTCSS.bcd(hz)
            command(tone + tone, 0x0B, log: L("→ CAT: CTCSS {1} Hz", String(format: "%.1f", hz)))
            command([0x4A, 0, 0, 0], 0x0A, log: "→ CAT: CTCSS ENC")
        } else {
            command([0x8A, 0, 0, 0], 0x0A, log: L("→ CAT: CTCSS wyłączony"))
        }
    }

    // Tych funkcji protokół binarny nie ma.
    func setPower(_ watts: Int) {}
    func setTuner(_ on: Bool) {}
    func startTune() {}
    func selectVFO(_ vfo: RigVFO) {}
    func selectReceiver(main: Bool) {}
    func exchangeReceivers() { onLog?(L("! Zamiana MAIN ⇄ SUB niedostępna przez CAT w tym radiu")) }
    var cwKeyer: RigCWKeyer { .none }
    func sendMorse(_ text: String) {}
    func setKeyerSpeed(_ wpm: Int) {}
    func stopMorse() {}
    override func sendRaw(_ command: String) {}

    override func received(_ data: Data) {
        guard Date() >= ignoreUntil else { return }                     // potwierdzenie komendy ustawiającej
        bytes += data
        while let next = expected.first, bytes.count >= next.length {
            let chunk = Array(bytes.prefix(next.length))
            bytes.removeFirst(next.length)
            expected.removeFirst()
            if loggedReplies < Self.replyLogLimit {
                loggedReplies += 1
                onLog?("← CAT " + chunk.map { String(format: "%02X", $0) }.joined(separator: " "))
            }
            switch next.kind {
            case .status:
                guard let hz = Self.frequency(chunk[0..<4]) else {            // rozjechane bajty - od nowa
                    expected.removeAll(); bytes.removeAll(); return
                }
                onReading?(RigReading(freqHz: hz, mode: Self.modes[chunk[4]]))
            case .sMeter:
                let n = Int(chunk[0] & 0x0F)                                 // 0-9 = S0-S9, 10-15 = S9+10…+60
                onReading?(RigReading(signalDB: Double(n <= 9 ? (n - 9) * 6 : (n - 9) * 10)))
            case .power:
                guard chunk[0] != 0xFF else { break }
                let fraction = Double(chunk[0] & 0x0F) / 15
                onReading?(RigReading(watts: fraction * Double(profile.ratedPower), raw: "PO \(chunk[0] & 0x0F)"))
            }
        }
        if expected.isEmpty { bytes.removeAll() }
    }
}

// MARK: Hamlib rigctld (dowolne radio obsługiwane przez Hamlib)

@MainActor
final class RigctldDriver: RigDriver {
    let profile: RigProfile
    var onReading: ((RigReading) -> Void)?
    var onLog: ((String) -> Void)?
    var onFailure: ((String) -> Void)?
    var onToken: ((String) -> Void)?
    private var connection: NWConnection?
    private var buffer = ""

    /// Zwykły (nie rozszerzony) protokół rigctl - ten sam w Hamlib rigctld i w CAT2RIG. Odpowiedzi nie mają
    /// etykiet, więc każda wysłana komenda czeka w kolejce na swoje linie: f, t, l, u - 1 linia; m - 2 linie
    /// (emisja, szerokość); komendy ustawiające - „RPRT n”. Błąd odczytu to jedna linia „RPRT -n”.
    private enum Reply {
        case freq, mode, ptt, level(String), function(String), report(String)
        var lines: Int { if case .mode = self { return 2 } else { return 1 } }
    }
    private var queue: [(reply: Reply, sentAt: Date)] = []
    private var collected: [String] = []
    /// Serwer podaje moc w W (Hamlib RFPOWER_METER_WATTS); CAT2RIG - tylko ułamek (RFPOWER_METER).
    private var wattsMeter = true
    /// „l ALC” - wyłączane po pierwszej odmowie (radio / serwer nie podaje ALC).
    private var alcMeter = true
    /// Serwer bez komend splitu (S / I / X - np. CAT2RIG): nadawanie na VFO B przez przełączanie VFO (V VFOB, F, V VFOA).
    private var splitCommands = true
    /// Serwer bez tonu CTCSS (C / U TONE) - bez ponawiania.
    private var toneCommands = true
    /// Tryb nadawania ze splitu - przy przejściu na przełączanie VFO ustawiany jeszcze raz na VFO B.
    private var pendingTXMode: RigMode?
    /// Śledzenie satelity: odpytywanie ograniczone do częstotliwości i PTT - wolne łącze (np. IC-706 przez
    /// CAT2RIG) nie nadążało z odczytami S-metra i trybu obok zapisów co sekundę (RPRT -5, odpowiedzi po 1,7 s).
    private var satActive = false
    /// Błąd w sekwencji przełączania VFO - radio mogło zostać na VFO B; następna aktualizacja zaczyna od V VFOA.
    private var vfoUncertain = false
    /// Moc i tuner - wyłączane po pierwszej odmowie (np. IC-706MKIIG przez CAT2RIG: RPRT -11).
    private var powerLevel = true
    private var tunerFunction = true

    init(profile: RigProfile) { self.profile = profile }

    func open() throws {
        guard let port = NWEndpoint.Port(rawValue: UInt16(clamping: profile.tcpPort)) else {
            throw SerialError.openFailed(L("nieprawidłowy port TCP"))
        }
        let connection = NWConnection(host: NWEndpoint.Host(profile.host), port: port, using: .tcp)
        self.connection = connection
        connection.stateUpdateHandler = { [weak self] state in
            Task { @MainActor in
                switch state {
                case .failed(let error):
                    self?.onFailure?(L("rigctld: {1}", error.localizedDescription))
                case .waiting(let error):
                    self?.onFailure?(L("rigctld niedostępny ({1}) - czy rigctld albo CAT2RIG działa?", error.localizedDescription))
                default: break
                }
            }
        }
        connection.start(queue: .main)
        receive()
    }

    func close() {
        connection?.cancel()
        connection = nil
        queue.removeAll()
        collected.removeAll()
    }

    func poll(meters: Bool, slow: Bool) {
        if let oldest = queue.first {
            guard Date().timeIntervalSince(oldest.sentAt) > 3 else { return }   // poprzednie odpytanie trwa
            queue.removeAll()                                                   // brak odpowiedzi - od nowa
            collected.removeAll()
        }
        if satActive {
            request("f", .freq)
            request("t", .ptt)
            return
        }
        var items: [(String, Reply)] = [("f", .freq), ("m", .mode), ("t", .ptt)]
        if meters {
            items += [("l SWR", .level("SWR")),
                      wattsMeter ? ("l RFPOWER_METER_WATTS", .level("RFPOWER_METER_WATTS"))
                                 : ("l RFPOWER_METER", .level("RFPOWER_METER"))]
            if alcMeter { items.append(("l ALC", .level("ALC"))) }
        } else {
            items.append(("l STRENGTH", .level("STRENGTH")))
        }
        if slow {
            if powerLevel { items.append(("l RFPOWER", .level("RFPOWER"))) }
            if tunerFunction { items.append(("u TUNER", .function("TUNER"))) }
        }
        for (command, reply) in items { request(command, reply) }
    }

    /// Moc jako ułamek mocy maksymalnej (Hamlib RFPOWER 0…1).
    func setPower(_ watts: Int) {
        let fraction = Double(min(max(watts, 1), profile.ratedPower)) / Double(profile.ratedPower)
        request("L RFPOWER " + String(format: "%.3f", fraction), .report("L RFPOWER"), log: true)
    }

    func setTuner(_ on: Bool) { request(on ? "U TUNER 1" : "U TUNER 0", .report("U TUNER"), log: true) }
    func startTune() { request("G TUNE", .report("G TUNE"), log: true) }
    func selectVFO(_ vfo: RigVFO) { request(vfo == .a ? "V VFOA" : "V VFOB", .report("V"), log: true) }
    func selectReceiver(main: Bool) { request(main ? "V Main" : "V Sub", .report("V"), log: true) }
    func exchangeReceivers() { request("G XCHG", .report("G XCHG"), log: true) }

    var hasPowerMeter: Bool { true }

    func ptt(_ on: Bool) { request(on ? "T 1" : "T 0", .report("T"), log: true) }
    func sendRaw(_ command: String) {}
    var cwKeyer: RigCWKeyer { .text(limit: 50) }
    func sendMorse(_ text: String) { request("b \(text)", .report("b"), log: true) }
    func setKeyerSpeed(_ wpm: Int) { request("L KEYSPD \(wpm)", .report("L KEYSPD"), log: true) }
    func stopMorse() { request("\\stop_morse", .report("stop_morse"), log: true) }

    func setFrequency(_ hz: Int) { request("F \(hz)", .report("F"), log: true) }

    // MARK: Satelity

    private static func modeName(_ mode: RigMode) -> String {
        switch mode {
        case .lsb: return "LSB"
        case .usb: return "USB"
        case .cwU: return "CW"
        case .cwL: return "CWR"
        case .am, .amN: return "AM"
        case .fm, .fmN: return "FM"
        case .rttyL: return "RTTY"
        case .rttyU: return "RTTYR"
        case .dataL: return "PKTLSB"
        case .dataU: return "PKTUSB"
        case .dataFM: return "PKTFM"
        }
    }

    /// Split: S 1 VFOB, X - tryb nadawania; tryb satelitarny: U SATMODE 1, tryby na Main / Sub.
    func satPrepare(_ layout: SatLayout, rxMode: RigMode?, txMode: RigMode?) {
        satActive = true
        vfoUncertain = false
        switch layout {
        case .split:
            if let rxMode { setMode(rxMode, hz: 0) }
            pendingTXMode = txMode
            if splitCommands {
                request("S 1 VFOB", .report("S"), log: true)
                if let txMode { request("X \(Self.modeName(txMode)) 0", .report("X"), log: true) }
            } else {
                emulatedTXMode()
            }
        case .satMode:
            request("U SATMODE 1", .report("U SATMODE"), log: true)
            if let txMode { request("V Main", .report("V")); setMode(txMode, hz: 0) }
            if let rxMode { request("V Sub", .report("V")); setMode(rxMode, hz: 0) }
        case .rxOnly, .twoRadios:
            if let rxMode { setMode(rxMode, hz: 0) }
        }
    }

    func satUpdate(_ layout: SatLayout, rx: Int?, tx: Int?) {
        // serwer / radio jeszcze nie odpowiedział na poprzednie - pomijamy tę sekundę (bez narastającej kolejki)
        guard queue.count <= 1 else { return }
        if vfoUncertain {
            vfoUncertain = false
            request("V VFOA", .report("V"))
        }
        switch layout {
        case .split:
            if splitCommands {
                if let rx { request("F \(rx)", .report("F")) }
                if let tx { request("I \(tx)", .report("I")) }
            } else {
                // bez komend splitu: VFO B (nadawanie), potem z powrotem VFO A (odbiór) - split włącz w radiu
                if let tx { request("V VFOB", .report("V")); request("F \(tx)", .report("F")); request("V VFOA", .report("V")) }
                if let rx { request("F \(rx)", .report("F")) }
            }
        case .satMode:
            if let tx { request("V Main", .report("V")); request("F \(tx)", .report("F")); request("V Sub", .report("V")) }
            if let rx { request("F \(rx)", .report("F")) }
        case .rxOnly, .twoRadios:
            if let rx { request("F \(rx)", .report("F")) }
        }
    }

    func satTXSwitchesVFO(_ layout: SatLayout) -> Bool {
        layout == .satMode || (layout == .split && !splitCommands)
    }

    /// Tryb nadawania na VFO B bez komendy X.
    private func emulatedTXMode() {
        guard let mode = pendingTXMode else { return }
        request("V VFOB", .report("V"))
        request("M \(Self.modeName(mode)) 0", .report("M"))
        request("V VFOA", .report("V"))
    }

    func satFinish(_ layout: SatLayout) {
        satActive = false
        if layout == .split, !splitCommands { request("V VFOA", .report("V")) }        // na pewno z powrotem na VFO A
        if layout == .split, splitCommands { request("S 0 VFOA", .report("S"), log: true) }
        if layout == .satMode { request("U SATMODE 0", .report("U SATMODE"), log: true) }
    }

    /// Przemiennik: R - kierunek przesunięcia, O - przesunięcie (Hz), \set_ctcss_sql i U TSQL - ton z blokadą szumów.
    func setRepeater(shiftHz: Int, toneHz: Double?) {
        request("R " + (shiftHz == 0 ? "0" : (shiftHz > 0 ? "+" : "-")), .report("R"), log: true)
        if shiftHz != 0 { request("O \(abs(shiftHz))", .report("O"), log: true) }
        if let toneHz {
            let tenths = Int((toneHz * 10).rounded())
            request("C \(tenths)", .report("C"), log: true)
            request("\\set_ctcss_sql \(tenths)", .report("set_ctcss_sql"), log: true)
            request("U TONE 0", .report("U TONE"))
            request("U TSQL 1", .report("U TSQL"), log: true)
        } else {
            request("U TSQL 0", .report("U TSQL"), log: true)
            request("U TONE 0", .report("U TONE"))
        }
    }

    /// C - ton CTCSS w dziesiątych Hz, U TONE - koder tonu.
    func setCTCSS(_ hz: Double?, layout: SatLayout) {
        guard toneCommands else {
            if hz != nil { onLog?(L("! Serwer rigctld nie obsługuje tonu CTCSS (C, U TONE) - włącz ton w radiu")) }
            return
        }
        if layout == .satMode { request("V Main", .report("V")) }
        if let hz { request("C \(Int((hz * 10).rounded()))", .report("C"), log: true) }
        request(hz == nil ? "U TONE 0" : "U TONE 1", .report("U TONE"), log: true)
        if layout == .satMode { request("V Sub", .report("V")) }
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
        request("M \(name) 0", .report("M"), log: true)
    }

    private func request(_ command: String, _ reply: Reply, log: Bool = false) {
        guard let connection else { return }
        queue.append((reply, Date()))
        connection.send(content: Data((command + "\n").utf8), completion: .contentProcessed { _ in })
        if log { onLog?("→ " + command) }
    }

    private func receive() {
        connection?.receive(minimumIncompleteLength: 1, maximumLength: 4096) { [weak self] data, _, complete, error in
            Task { @MainActor in
                guard let self else { return }
                if let data, !data.isEmpty { self.handle(String(decoding: data, as: UTF8.self)) }
                if complete || error != nil {
                    self.onFailure?(L("rigctld zamknął połączenie"))
                    return
                }
                self.receive()
            }
        }
    }

    private func handle(_ text: String) {
        buffer += text
        while let index = buffer.firstIndex(of: "\n") {
            let line = String(buffer[..<index]).trimmingCharacters(in: .whitespaces)
            buffer.removeSubrange(...index)
            guard let current = queue.first else { continue }          // nic nie oczekiwało tej linii
            collected.append(line)
            let failed = line.hasPrefix("RPRT")
            guard failed || collected.count >= current.reply.lines else { continue }
            queue.removeFirst()
            let lines = collected
            collected.removeAll()
            complete(current.reply, lines, failed: failed)
        }
        if buffer.count > 4096 { buffer = "" }
    }

    private func complete(_ reply: Reply, _ lines: [String], failed: Bool) {
        // „RPRT 0” po komendzie ustawiającej - OK; inne RPRT - błąd (np. -11: radio / serwer tego nie obsługuje)
        if failed {
            let report = lines.last ?? ""
            switch reply {
            case .level("RFPOWER_METER_WATTS"):
                wattsMeter = false                                       // CAT2RIG: następnym razem RFPOWER_METER
            case .level("ALC"):
                alcMeter = false
            case .level("RFPOWER"):
                powerLevel = false                                       // radio / serwer nie podaje mocy
            case .function("TUNER"):
                tunerFunction = false
            case .report("S"), .report("I"), .report("X"):
                if splitCommands, report.contains("-11") || report.contains("-4") {
                    splitCommands = false
                    onLog?(L("! Serwer rigctld nie obsługuje splitu (S, I, X) - nadawanie na VFO B przez przełączanie VFO; włącz SPLIT w radiu"))
                    emulatedTXMode()
                } else if report != "RPRT 0" { onLog?("← " + report) }
            case .report("set_ctcss_sql"):
                if report.contains("-9") {
                    onLog?(L("! Radio odrzuciło częstotliwość tonu (RPRT -9) - duplex i TSQL włączone, ton ustaw w radiu"))
                } else if report != "RPRT 0" { onLog?("← set_ctcss_sql: " + report) }
            case .report("C"), .report("U TONE"):
                if toneCommands, report.contains("-11") || report.contains("-4") {
                    toneCommands = false
                    onLog?(L("! Serwer rigctld nie obsługuje tonu CTCSS (C, U TONE) - włącz ton w radiu"))
                } else if report != "RPRT 0" { onLog?("← " + report) }
            case .report(let command) where (command == "V" || command == "F") && satActive && !splitCommands:
                vfoUncertain = true                                      // przełączanie VFO przerwane
                onLog?("← " + report)
            case .report(let command) where report != "RPRT 0":
                onLog?("← " + command + ": " + report)
            case .report:
                break
            default:
                break
            }
            onReading?(RigReading())                                     // odpowiedź = serwer żyje
            return
        }
        let value = lines.first ?? ""
        switch reply {
        case .freq:
            if let hz = Double(value) { onReading?(RigReading(freqHz: Int(hz.rounded()))) }
        case .mode:
            if let mode = Self.mode(value.uppercased()) { onReading?(RigReading(mode: mode)) }
        case .ptt:
            onReading?(RigReading(transmitting: value != "0"))
        case .level(let name):
            guard let number = Double(value) else { return }
            switch name {
            case "SWR": onReading?(RigReading(swr: number, raw: "SWR \(number)"))
            case "RFPOWER_METER_WATTS": onReading?(RigReading(watts: number, raw: "PO \(number) W"))
            case "RFPOWER_METER":
                onReading?(RigReading(watts: number * Double(profile.ratedPower), raw: "PO \(Int(number * 100)) %"))
            case "RFPOWER": onReading?(RigReading(powerSetting: Int((number * Double(profile.ratedPower)).rounded())))
            case "STRENGTH": onReading?(RigReading(signalDB: number))           // dB względem S9
            case "ALC": onReading?(RigReading(alc: min(max(number, 0), 1), raw: "ALC \(number)"))
            default: break
            }
        case .function(let name):
            if name == "TUNER" { onReading?(RigReading(tunerOn: value != "0")) }
        case .report:
            onReading?(RigReading())
        }
    }

    static func mode(_ name: String) -> RigMode? {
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
}

/// Tabela kalibracji miernika: pary (odczyt, wartość) rosnąco; interpolacja liniowa, poza zakresem - skrajne.
enum MeterTable {
    static func interpolate(_ raw: Double, _ table: [(Double, Double)]) -> Double {
        guard let first = table.first, let last = table.last else { return raw }
        if raw <= first.0 { return first.1 }
        if raw >= last.0 { return last.1 }
        for i in 1..<table.count where raw <= table[i].0 {
            let (x0, y0) = table[i - 1], (x1, y1) = table[i]
            return y0 + (raw - x0) * (y1 - y0) / (x1 - x0)
        }
        return last.1
    }
}
