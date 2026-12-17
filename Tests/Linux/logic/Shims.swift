import Foundation
struct CLLocationCoordinate2D { var latitude: Double; var longitude: Double }
/// Zamiennik tłumaczeń: wstawia argumenty w {1}, {2}…
func L(_ key: String, _ args: Any...) -> String {
    var s = key
    for (i, a) in args.enumerated() { s = s.replacingOccurrences(of: "{\(i + 1)}", with: "\(a)") }
    return s
}
enum QRZClient {
    static func baseCall(_ call: String) -> String {
        let parts = call.uppercased().split(separator: "/").map(String.init)
        return parts.filter { $0.contains(where: \.isNumber) }.max(by: { $0.count < $1.count }) ?? call.uppercased()
    }
}
struct QSO { var extra: [String: String] = [:] }
struct DXSpot { var frequencyHz: Int; var comment: String }
enum LogFrequency { static func band(for hz: Int) -> String? { hz >= 14_000_000 && hz <= 14_350_000 ? "20m" : (hz >= 7_000_000 && hz <= 7_200_000 ? "40m" : nil) } }
