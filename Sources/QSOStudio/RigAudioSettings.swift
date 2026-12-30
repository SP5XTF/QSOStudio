import Foundation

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
    var txEQ: Bool?
    var txEQPreset: String?
    var txEQGains: [Double]?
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
