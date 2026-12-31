import Foundation

protocol ObservableObject: AnyObject {}
struct ChangePublisher { func send() {} }
extension ObservableObject { var objectWillChange: ChangePublisher { ChangePublisher() } }
@propertyWrapper struct Published<Value> {
    var wrappedValue: Value
    init(wrappedValue: Value) { self.wrappedValue = wrappedValue }
}
func L(_ key: String, _ args: Any...) -> String {
    var s = key
    for (i, a) in args.enumerated() { s = s.replacingOccurrences(of: "{\(i + 1)}", with: "\(a)") }
    return s
}
@MainActor final class IcomDriver {}
@MainActor final class PTTLinePort {
    static let shared = PTTLinePort()
    func releaseAll() {}
    func set(path: String, rts: Bool, on: Bool) -> String? { nil }
}
enum RigPreset {
    static let dualReceiverModels: [String] = [], yaesu8DigitModels: [String] = [], noCatPTTModels: [String] = []
}
enum Bands {
    static func name(for hz: Int) -> String? { hz / 1_000_000 == 14 ? "20m" : hz / 1_000_000 == 7 ? "40m" : nil }
}
func formatFrequency(_ hz: Int) -> String { String(hz) }

/// FT-710 na drugim końcu portu: pamięta szerokość dla każdego trybu, jak radio.
@MainActor final class FakeRadio {
    static var shared = FakeRadio()
    var freq = 14_300_000, mode = "2", shift = 0, tx = "0", refuseFilter = false
    var width: [String: Int] = ["2": 20, "1": 20, "3": 10, "C": 11]
    var log: [String] = []
    /// Komendy ustawiające filtr i pytania o niego.
    var filterSets: [String] { log.filter { ($0.hasPrefix("SH") || $0.hasPrefix("IS")) && $0.count > 3 } }
    var filterAsks: Int { log.filter { $0 == "SH0" }.count }

    func handle(_ command: String) -> String {
        log.append(command)
        let fixed = ["4", "5", "A", "B", "D"].contains(mode)
        switch command {
        case "FA": return String(format: "FA%09ld;", freq)
        case "MD0": return "MD0" + mode + ";"
        case "TX": return "TX" + tx + ";"
        case "SH0": return fixed || refuseFilter ? "?;" : String(format: "SH00%02ld;", width[mode] ?? 0)
        case "IS0": return fixed || refuseFilter ? "?;" : (shift < 0 ? "IS00-" : "IS00+") + String(format: "%04ld;", abs(shift))
        case "ID": return "ID0800;"
        default: break
        }
        if command.hasPrefix("MD0") { mode = String(command.suffix(1)) }
        if command.hasPrefix("FA") { freq = Int(command.dropFirst(2)) ?? freq }
        if command.hasPrefix("SH00"), let w = Int(command.suffix(2)) { width[mode] = w }
        if command.hasPrefix("IS00"), let s = Int(command.suffix(5)) { shift = s }
        if command == "TX1" || command == "TX0" { tx = String(command.suffix(1)) }
        return ""
    }
}
@MainActor final class SerialPort {
    nonisolated static func availablePorts() -> [String] { ["/dev/test"] }
    var onData: (@Sendable (Data) -> Void)?
    var sendOnTerminate: String?
    func open(path: String, baud: Int, stopBits: Int, rtsCts: Bool) throws {}
    func close() { onData = nil }
    func setControlLines(on: Bool) {}
    func setLine(rts: Bool, on: Bool) -> Bool { true }
    func write(_ text: String) {
        let reply = text.split(separator: ";").map { FakeRadio.shared.handle(String($0)) }.joined()
        if !reply.isEmpty { onData?(Data(reply.utf8)) }
    }
}
