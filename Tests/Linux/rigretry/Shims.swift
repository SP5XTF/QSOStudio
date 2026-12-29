import Foundation

@MainActor var testDriver: ((RigProfile) -> RigDriver)?

enum SerialError: LocalizedError {
    case openFailed(String)
    var errorDescription: String? { if case .openFailed(let s) = self { return s }; return nil }
}
@MainActor final class SerialPort {
    static var available: [String] = []
    nonisolated static func availablePorts() -> [String] { MainActor.assumeIsolated { available } }
    func setLine(rts: Bool, on: Bool) -> Bool { true }
}
@MainActor class SerialRigDriver { let port = SerialPort() }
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
    static func name(for hz: Int) -> String? { hz / 1_000_000 == 14 ? "20m" : hz / 1_000_000 == 145 ? "2m" : nil }
}
func formatFrequency(_ hz: Int) -> String { String(hz) }

/// Sterownik podstawiony: liczy otwarcia i komendy, odpowiada tylko na żądanie testu.
@MainActor final class FakeDriver: RigDriver {
    var onReading: ((RigReading) -> Void)?
    var onLog: ((String) -> Void)?
    var onFailure: ((String) -> Void)?
    var onToken: ((String) -> Void)?
    var openError: String?
    var closed = false, polls = 0, sent: [String] = []
    func open() throws { if let openError { throw SerialError.openFailed(openError) } }
    func close() { closed = true }
    func poll(meters: Bool, slow: Bool) { polls += 1 }
    func setPower(_ watts: Int) {}
    func setTuner(_ on: Bool) {}
    var hasPowerMeter: Bool { false }
    func selectVFO(_ vfo: RigVFO) {}
    func selectReceiver(main: Bool) {}
    func exchangeReceivers() {}
    func startTune() {}
    func setFrequency(_ hz: Int) { sent.append("F \(hz)") }
    func setMode(_ mode: RigMode, hz: Int) { sent.append("M \(mode.rawValue)") }
    func setWideDataFilter() {}
    func ptt(_ on: Bool) { sent.append(on ? "T 1" : "T 0") }
    func sendRaw(_ command: String) {}
    var cwKeyer: RigCWKeyer { .none }
    func sendMorse(_ text: String) {}
    func setKeyerSpeed(_ wpm: Int) {}
    func stopMorse() {}
    func satPrepare(_ layout: SatLayout, rxMode: RigMode?, txMode: RigMode?) {}
    func satUpdate(_ layout: SatLayout, rx: Int?, tx: Int?) {}
    func satFinish(_ layout: SatLayout) {}
    func setCTCSS(_ hz: Double?, layout: SatLayout) {}
    func satTXSwitchesVFO(_ layout: SatLayout) -> Bool { false }
    func setRepeater(shiftHz: Int, toneHz: Double?) {}
}
