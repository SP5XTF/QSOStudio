import Foundation

struct CLLocationCoordinate2D { var latitude: Double; var longitude: Double }
enum LogFrequency {
    static func band(for hz: Int) -> String? { hz / 1_000_000 == 14 ? "20m" : hz / 1_000_000 == 7 ? "40m" : nil }
}
