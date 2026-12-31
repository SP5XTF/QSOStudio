import Foundation

/// DSP odsłuchu: redukcja szumu, APF, korektor i filtr. Każde radio ma dwa zestawy - SSB (też CW, AM i emisje cyfrowe) i FM.
/// Pola opcjonalne: brak w zapisie - wartość z `off`.
struct RigDSP: Codable, Equatable {
    var nrLevel: Int?
    var nrVoiceBand: Bool?
    var nrAGC: Bool?
    var nrANF: Bool?
    var nrNB: Bool?
    var aiStrength: Double?
    var apf: Bool?
    var apfBandwidth: Double?
    var eq: Bool?
    var eqPreset: String?
    var eqGains: [Double]?
    // filtr odsłuchu (pasmo i wycięcia)
    var filter: Bool?
    var filterLow: Double?
    var filterHigh: Double?
    var notches: [Double]?
    // od wersji po 1.1.1
    var nrSNB: Bool?
    var nr4Strength: Double?
    var binaural: Bool?
    var squelch: Bool?
    var squelchSensitivity: Double?

    /// Wszystko wyłączone - zestaw, którego jeszcze nie ustawiono, nie przejmuje niczego po poprzednim.
    static let off = RigDSP(nrLevel: 0, nrVoiceBand: false, nrAGC: true, nrANF: false, nrNB: false, aiStrength: 0.7,
                            apf: false, apfBandwidth: 100, eq: false, eqPreset: "flat",
                            filter: false, filterLow: 300, filterHigh: 2700, notches: [],
                            nrSNB: false, nr4Strength: 0.5, binaural: false, squelch: false, squelchSensitivity: 0.5)

    /// Zestaw bez braków - żadne pole nie zostaje po poprzednim zestawie.
    var filled: RigDSP {
        let o = Self.off
        return RigDSP(nrLevel: nrLevel ?? o.nrLevel, nrVoiceBand: nrVoiceBand ?? o.nrVoiceBand, nrAGC: nrAGC ?? o.nrAGC,
                      nrANF: nrANF ?? o.nrANF, nrNB: nrNB ?? o.nrNB, aiStrength: aiStrength ?? o.aiStrength,
                      apf: apf ?? o.apf, apfBandwidth: apfBandwidth ?? o.apfBandwidth, eq: eq ?? o.eq,
                      eqPreset: eqPreset ?? o.eqPreset, eqGains: eqGains, filter: filter ?? o.filter,
                      filterLow: filterLow ?? o.filterLow, filterHigh: filterHigh ?? o.filterHigh, notches: notches ?? o.notches,
                      nrSNB: nrSNB ?? o.nrSNB, nr4Strength: nr4Strength ?? o.nr4Strength, binaural: binaural ?? o.binaural,
                      squelch: squelch ?? o.squelch, squelchSensitivity: squelchSensitivity ?? o.squelchSensitivity)
    }

    /// Kod trybu radia (`RigMode`): FM, DATA-FM i FM-N. nil - radio jeszcze nie podało trybu.
    static func isFM(_ modeCode: String) -> Bool? { modeCode.isEmpty ? nil : ["4", "A", "B"].contains(modeCode) }
    /// BIN działa w CW, a blokada szumów w SSB i AM - zestaw SSB jest wspólny dla tych emisji i cyfrowych, a tam by
    /// przeszkadzały. Bez połączonego radia (tryb nieznany) decyduje sam przełącznik.
    static func allowsBinaural(_ modeCode: String) -> Bool { ["", "3", "7"].contains(modeCode) }
    static func allowsSquelch(_ modeCode: String) -> Bool { ["", "1", "2", "5", "D"].contains(modeCode) }
}

/// Ustawienia audio jednego radia. Głośniki / słuchawki i mikrofon należą do Maca, więc są wspólne dla wszystkich
/// radiostacji (`AudioSettings`). Pola opcjonalne: brak w zapisie - przy przełączeniu zostaje bieżąca wartość.
struct RigAudioSettings: Codable, Equatable {
    /// UID urządzeń wskazanych przez użytkownika; nil - jeszcze nie wybrano dla tego radia.
    var radioIn: String?
    var radioOut: String?
    var inputChannel: String?
    var rxVolume: Float?
    var txVolume: Float?
    var txOverUSB: Bool?
    var txEQ: Bool?
    var txEQPreset: String?
    var txEQGains: [Double]?
    var ssb: RigDSP?
    var fm: RigDSP?
    /// Ostatnio używany zestaw - zanim radio poda tryb.
    var lastFM: Bool?

    /// Radio bez zapisanych ustawień: DSP i korektor nadawania wyłączone, a nie przejęte po poprzednim radiu. Głośności
    /// i urządzenia Maca zostają bieżące.
    static func fresh(radioIn: String?, radioOut: String?) -> RigAudioSettings {
        RigAudioSettings(radioIn: radioIn, radioOut: radioOut, inputChannel: "auto", txEQ: false, txEQPreset: "flat", ssb: .off, fm: .off)
    }
}

extension RigAudioSettings {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        radioIn = try c.decodeIfPresent(String.self, forKey: .radioIn)
        radioOut = try c.decodeIfPresent(String.self, forKey: .radioOut)
        inputChannel = try c.decodeIfPresent(String.self, forKey: .inputChannel)
        rxVolume = try c.decodeIfPresent(Float.self, forKey: .rxVolume)
        txVolume = try c.decodeIfPresent(Float.self, forKey: .txVolume)
        txOverUSB = try c.decodeIfPresent(Bool.self, forKey: .txOverUSB)
        txEQ = try c.decodeIfPresent(Bool.self, forKey: .txEQ)
        txEQPreset = try c.decodeIfPresent(String.self, forKey: .txEQPreset)
        txEQGains = try c.decodeIfPresent([Double].self, forKey: .txEQGains)
        // zapis z 1.1.0 i 1.1.1: jeden zestaw DSP, pola na tym samym poziomie - to zestaw SSB
        ssb = try c.decodeIfPresent(RigDSP.self, forKey: .ssb) ?? RigDSP(from: decoder)
        fm = try c.decodeIfPresent(RigDSP.self, forKey: .fm)
        lastFM = try c.decodeIfPresent(Bool.self, forKey: .lastFM)
    }
}

/// Pamięć ustawień audio wszystkich radiostacji (klucz: id radia). Osobno od `RigProfile`: zapis z okna Radiostacje
/// (kopia profilu sprzed zmian audio) cofałby wybór urządzeń.
struct RigAudioMemory {
    static let key = "audio.perRig"
    private let defaults: UserDefaults
    private(set) var all: [String: RigAudioSettings] = [:]

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.key),
           let saved = try? JSONDecoder().decode([String: RigAudioSettings].self, from: data) { all = saved }
    }

    subscript(id: UUID) -> RigAudioSettings? { all[id.uuidString] }

    /// Zapis tylko przy zmianie. Zwraca true, gdy coś zapisano.
    @discardableResult
    mutating func store(_ settings: RigAudioSettings, for id: UUID) -> Bool {
        guard all[id.uuidString] != settings else { return false }
        all[id.uuidString] = settings
        if let data = try? JSONEncoder().encode(all) { defaults.set(data, forKey: Self.key) }
        return true
    }

    /// Urządzenia przypisane do którejkolwiek radiostacji - nie nadają się na zastępcze głośniki ani mikrofon.
    var radioUIDs: Set<String> { Set(all.values.flatMap { [$0.radioIn, $0.radioOut].compactMap { $0 } }) }
}

/// Dobór urządzenia z bieżącej listy. Rozpoznaje je po UID, bo numer (AudioDeviceID) zmienia się po ponownym
/// podłączeniu i może przypaść innemu urządzeniu.
enum AudioDeviceChoice {
    /// Urządzenie radia. Gdy wskazane jest odłączone: 0 (brak), nigdy inne urządzenie - mogłoby należeć do drugiego
    /// radia. Bez wskazania: bieżące, potem z zapisu ogólnego, potem dobór po nazwie.
    static func radio(wanted: String?, current: UInt32, saved: String?, in list: [AudioDevice],
                      looksLikeRadio: (String) -> Bool) -> UInt32 {
        if let wanted, !wanted.isEmpty { return list.first { $0.uid == wanted }?.id ?? 0 }
        if list.contains(where: { $0.id == current }) { return current }
        return id(saved, in: list) ?? list.first { looksLikeRadio($0.name) }?.id ?? 0
    }

    /// Głośniki albo mikrofon Maca: wskazane, gdy jest (także gdy właśnie wróciło, np. monitor po wybudzeniu);
    /// inaczej bieżące, a na końcu pierwsze, które nie należy do żadnego radia.
    static func mac(wanted: String?, current: UInt32, excluding: UInt32, radioUIDs: Set<String>, in list: [AudioDevice],
                    looksLikeRadio: (String) -> Bool) -> UInt32 {
        if let found = id(wanted, in: list), found != excluding { return found }
        if current != excluding, list.contains(where: { $0.id == current }) { return current }
        let free = list.filter { !looksLikeRadio($0.name) && $0.id != excluding }
        return (free.first { !radioUIDs.contains($0.uid) } ?? free.first)?.id ?? 0
    }

    private static func id(_ uid: String?, in list: [AudioDevice]) -> UInt32? {
        guard let uid, !uid.isEmpty else { return nil }
        return list.first { $0.uid == uid }?.id
    }
}
