import Foundation

/// Zamienniki typów z programu, których używają Contest.swift i ContestCalendar.swift.
func L(_ key: String, _ args: Any...) -> String {
    var s = key
    for (i, a) in args.enumerated() { s = s.replacingOccurrences(of: "{\(i + 1)}", with: "\(a)") }
    return s
}
struct QSO {
    var call: String
    var start = Date(timeIntervalSince1970: 1_800_000_000)
    var freqHz = 14_080_000
    var mode = "RTTY"
    var rstSent = "599", rstRcvd = "599"
    var extra: [String: String] = [:]
}
enum ADIF {
    static let programVersion = "test"
    static func ascii(_ s: String) -> String { s }
}
