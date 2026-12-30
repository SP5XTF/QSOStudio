import Foundation

// Zamienniki Combine, AppKit i klas programu dla prawdziwego CWManager.
protocol ObservableObject: AnyObject {}
@propertyWrapper struct Published<Value> {
    var wrappedValue: Value
    init(wrappedValue: Value) { self.wrappedValue = wrappedValue }
}
func L(_ key: String, _ args: Any...) -> String {
    var s = key
    for (i, a) in args.enumerated() { s = s.replacingOccurrences(of: "{\(i + 1)}", with: "\(a)") }
    return s
}
final class NSPasteboard {
    enum Kind { case string }
    static let general = NSPasteboard()
    func clearContents() {}
    func setString(_ text: String, forType: Kind) {}
}
enum Morse { static let table: [Character: String] = ["E": ".", "T": "-", "5": "....."] }
final class CWDecoder {
    enum Event { case provisional(String), word(String), status(Double, Double, Double, Bool) }
    var onEvent: ((Event) -> Void)?
    func setPaused(_ on: Bool) {}
    func setAPF(_ on: Bool) {}
    func configure(useModel: Bool, extraWords: [String]) {}
    func append(_ samples: [Float], sampleRate: Double) {}
    func lockPitch(_ hz: Double?) {}
}
final class CWSidetone {
    func play(_ text: String, wpm: Double, pitch: Double, volume: Float, device: UInt32) {}
    func stop() {}
}
/// Klucznik bez portu: zapisuje, co dostał.
final class CWKeyer {
    enum Line: String { case dtr = "DTR", rts = "RTS" }
    enum Outcome { case completed, stopped, failed(String) }
    static var sent: [String] = []
    static func duration(of text: String, wpm: Double) -> Double { 1 }
    func open(path: String, line: Line) throws { Self.sent.append("open \(path) \(line.rawValue)") }
    func close() {}
    func stop() {}
    func send(_ text: String, wpm: Double, progress: @escaping (Double) -> Void, done: @escaping (Outcome) -> Void) { Self.sent.append(text) }
}
final class SampleTap { func set(_ name: String, _ tap: (([Float], Double) -> Void)?) {} }
@MainActor final class AudioManager { let sampleTap = SampleTap(); var speakerOut: UInt32?; func setAPFCenter(_ hz: Double) {} }
struct QSO { var call = "" }
@MainActor final class LogbookStore { var myCall = "SP5DNA"; var qsos: [QSO] = [] }
enum QRZClient { static func baseCall(_ call: String) -> String { call } }
enum RigCWKeyer { case none, ft710Memory, text(limit: Int) }
enum RigProtocol { case yaesu, yaesuBinary, kenwood, elecraft, icom, hamlib, rigctld }
struct RigProfile { var model: String; var proto: RigProtocol }
@MainActor final class IcomDriver { var breakIn: Int?; func requestBreakIn() {}; func setBreakIn(_ value: Int) {} }

/// Radio: odpowiada z tabeli, komendy ustawiające zapisuje i stosuje.
@MainActor final class CATClient {
    var selectedProfile: RigProfile?
    var isConnected = true
    var selectedPort = "/dev/cu.usbserial-0"
    var ports = ["/dev/cu.usbserial-0", "/dev/cu.usbserial-1"]
    var modeCode = "3", modeName = "CW", txTimeout = 60.0
    var cwKeyer = RigCWKeyer.none
    var activeIcomDriver: IcomDriver?
    var state: [String: String] = [:]
    var sent: [String] = [], asked: [String] = []
    var isFT710: Bool { selectedProfile?.model.contains("FT-710") == true }
    init(_ model: String, _ proto: RigProtocol, _ state: [String: String]) { selectedProfile = RigProfile(model: model, proto: proto); self.state = state }
    func query(_ command: String, expect: String) async -> String? {
        asked.append(command)
        return state[expect].map { expect + $0 }
    }
    func send(_ command: String) {
        sent.append(command)
        for key in state.keys where command.hasPrefix(key) { state[key] = String(command.dropFirst(key.count).dropLast()) }
    }
    func setMode(_ code: String) { modeCode = code; modeName = "CW" }
    func setKeyerSpeed(_ wpm: Int) {}
    func sendMorse(_ text: String) {}
    func stopMorse() {}
}
