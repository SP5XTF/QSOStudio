import Foundation

// Zamienniki Combine, AppKit i klas programu dla prawdziwych JS8Receiver i JS8Manager.
final class AnyCancellable {}
protocol ObservableObject: AnyObject {}
final class Subject<Value> {
    var value: Value
    var handlers: [(Value) -> Void] = []
    init(_ value: Value) { self.value = value }
    func removeDuplicates() -> Subject<Value> { self }
    func sink(_ handler: @escaping (Value) -> Void) -> AnyCancellable { handlers.append(handler); handler(value); return AnyCancellable() }
}
@propertyWrapper struct Published<Value> {
    private let subject: Subject<Value>
    init(wrappedValue: Value) { subject = Subject(wrappedValue) }
    var wrappedValue: Value {
        get { subject.value }
        nonmutating set { subject.handlers.forEach { $0(newValue) }; subject.value = newValue }
    }
    var projectedValue: Subject<Value> { subject }
}
func L(_ key: String, _ args: Any...) -> String { key }
final class NSPasteboard {
    enum Kind { case string }
    nonisolated(unsafe) static let general = NSPasteboard()
    var text = ""
    func clearContents() { text = "" }
    func setString(_ text: String, forType: Kind) { self.text = text }
}
struct CLLocationCoordinate2D { var latitude: Double; var longitude: Double }
/// Wejście testu ma już 12 kHz - filtr z Accelerate sprawdza się tylko na Macu.
final class Resampler12k {
    static let outputRate = 12_000.0
    func process(_ x: [Float], rate: Double) -> [Float] { x }
}
final class SampleTap: @unchecked Sendable {
    typealias Tap = @Sendable ([Float], Double) -> Void
    private let lock = NSLock()
    private var taps: [String: Tap] = [:]
    func set(_ name: String, _ tap: Tap?) { lock.lock(); taps[name] = tap; lock.unlock() }
    var names: [String] { lock.lock(); defer { lock.unlock() }; return taps.keys.sorted() }
    func feed(_ samples: [Float]) {
        lock.lock(); let all = Array(taps.values); lock.unlock()
        all.forEach { $0(samples, 12_000) }
    }
}
@MainActor final class AudioManager { let sampleTap = SampleTap() }
@MainActor final class LogbookStore { var myCall = "PJ4/K1ABC", myGrid = "KO02" }
enum QRZClient {
    static func baseCall(_ call: String) -> String {
        call.uppercased().split(separator: "/").map(String.init).filter { $0.contains(where: \.isNumber) }
            .max { $0.count < $1.count } ?? call.uppercased()
    }
}
struct PSKSpot: Equatable { let call: String; let freqHz: Int; let snr: Int; let mode: String; let grid: String; let time: Date }
@MainActor final class FT8Manager {
    var transmitting = false, txEnabled = false, halted = 0
    var spots: [PSKSpot] = []
    func haltTX(_ message: String? = nil) { halted += 1; txEnabled = false }
    func reportToPSK(_ received: [PSKSpot]) { spots += received }
}
@MainActor final class CATClient {
    @Published var rigFreq = 14_074_000
    var isConnected = true, digitalModeCode = "C", modes: [String] = [], widened = 0
    var activeFreq: Int { rigFreq }
    func tune(hz: Int, mode: String?) { rigFreq = hz; modes.append(mode ?? "-") }
    func setMode(_ code: String) { modes.append(code) }
    func widenDataFilter() { widened += 1 }
}
enum LogFrequency {
    static func band(for hz: Int) -> String? {
        [("160m", 1_810_000...2_000_000), ("80m", 3_500_000...3_800_000), ("40m", 7_000_000...7_200_000), ("30m", 10_100_000...10_150_000),
         ("20m", 14_000_000...14_350_000), ("17m", 18_068_000...18_168_000), ("15m", 21_000_000...21_450_000), ("12m", 24_890_000...24_990_000),
         ("10m", 28_000_000...29_700_000), ("6m", 50_000_000...54_000_000), ("2m", 144_000_000...146_000_000)].first { $0.1.contains(hz) }?.0
    }
}
struct CTYEntity { var name: String, latitude: Double, longitude: Double }
struct CTYTable { func lookup(_ call: String) -> (entity: CTYEntity, x: Int)? { (CTYEntity(name: "Fed. Rep. of Germany", latitude: 51, longitude: 10), 0) } }
@MainActor final class CTYDatabase { static let shared = CTYDatabase(); var table: CTYTable? = CTYTable() }
