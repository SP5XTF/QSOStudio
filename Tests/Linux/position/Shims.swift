import Foundation

struct CLLocationCoordinate2D { var latitude: Double; var longitude: Double }
protocol ObservableObject: AnyObject {}
@propertyWrapper struct Published<Value> { var wrappedValue: Value }
func L(_ key: String, _ args: Any...) -> String {
    var s = key
    for (i, a) in args.enumerated() { s = s.replacingOccurrences(of: "{\(i + 1)}", with: "\(a)") }
    return s
}

@MainActor final class CTYDatabase {
    static let shared = CTYDatabase()
    var table: CTYTable?
}

/// QRZ z podstawionymi odpowiedziami.
@MainActor final class QRZClient {
    enum Outcome { case found(QRZRecord), notFound, failed(String) }
    var canLookup = true
    var answers: [String: Outcome] = [:]
    func forget(_ call: String) {}
    func lookup(_ call: String) async -> Outcome { answers[Self.baseCall(call)] ?? .notFound }
    nonisolated static func baseCall(_ call: String) -> String {
        let parts = call.uppercased().split(separator: "/").map(String.init)
        return parts.filter { $0.contains(where: \.isNumber) }.max(by: { $0.count < $1.count }) ?? call.uppercased()
    }
}

/// Mapy Apple z podstawionymi miejscowościami; zapisuje zapytania.
@MainActor final class TownGeocoder {
    static let shared = TownGeocoder()
    var towns: [String: CLLocationCoordinate2D] = [:]
    var queries: [String] = []
    var delay: UInt64 = 0
    func coordinate(of query: String) async -> CLLocationCoordinate2D? {
        queries.append(query)
        if delay > 0 { try? await Task.sleep(nanoseconds: delay) }
        return towns[query]
    }
}
