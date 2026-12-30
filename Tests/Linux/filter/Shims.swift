import Foundation

/// Zamienniki otoczenia sekwencera FT8; sam sekwencer, CTYTable i reguły filtra są prawdziwe.
func L(_ key: String, _ args: Any...) -> String {
    var s = key
    for (i, a) in args.enumerated() { s = s.replacingOccurrences(of: "{\(i + 1)}", with: "\(a)") }
    return s
}
enum AppLog { static func info(_ a: String, _ b: String) {} }
enum FTHighlight { case cq }
enum FTMode { case ft8; var period: Double { 15 } }
enum QRZClient {
    static func baseCall(_ call: String) -> String {
        let parts = call.uppercased().split(separator: "/").map(String.init)
        return parts.filter { $0.contains(where: \.isNumber) }.max(by: { $0.count < $1.count }) ?? call.uppercased()
    }
}
@MainActor
final class CountryFilter {
    static let shared = CountryFilter()
    var rules = CountryFilterRules()
    func blocks(_ call: String?) -> Bool { call.map { rules.matches($0, table: table) } ?? false }
}
struct Prepared { var code = 1; var echo = ""; var samples: [Float] = []; func matches(_ s: String) -> Bool { true } }
final class Receiver {
    var prepared: [String] = []
    func prepare(_ text: String, mode: FTMode, f0: Double, sampleRate: Double, done: @escaping (Prepared) -> Void) { prepared.append(text) }
}
@MainActor
final class FT8Manager {
    var autoSequence = true, houndMode = false, holdTxFreq = false, skipTx1 = false, txFirst = false
    var txEnabled = false, stopUnlessCaller = false, qsoFromCQ = false, txStatusIsInfo = false
    var txStatus: String?
    var dxCall = "", dxGrid = "", loggedCall = "", myCallUpper = "SP5XTF"
    var reportSent = 0, reportReceived: String?, qsoStart: Date?
    var nextTx = 5, waitingCallers = 0, unansweredCount = 0
    var txFreq = 1500, houndCallFreq = 0, houndFoxFreq = 0, houndR3Sent = 0
    var txArmed = true, logged: [String] = []
    var callerPreference = FTCallerPreference.strongest
    var txMessages = ["", "", "", "", "", "CQ SP5XTF KO02"]
    var mode = FTMode.ft8
    var preparingSlot: Double?, txGeneration = 0
    let receiver = Receiver()
    func touch() {}
    func select(_ d: FTDecode) {}
    func logQSO() { logged.append(dxCall); loggedCall = QRZClient.baseCall(dxCall) }
    func distanceKm(to d: FTDecode) -> Double? { nil }
    func txBlockReason() -> String? { nil }
    func startTX(slot: Double, samples: [Float], text: String, index: Int) {}
    func generateMessages() {
        txMessages[0] = "\(dxCall) SP5XTF KO02"; txMessages[1] = "\(dxCall) SP5XTF -05"; txMessages[2] = "\(dxCall) SP5XTF R-05"
    }
}
